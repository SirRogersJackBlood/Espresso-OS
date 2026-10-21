// SPDX-License-Identifier: GPL-2.0-only
/*
 * redtail - RedTail-X 4+2 Reed-Solomon erasure coding, C port for Core.
 *
 * Port of DarkRock src/storage.rs (Mik3XC/DarkRock):
 *   - 1 MiB stripes = 4 data shards x 256 KiB, plus 2 parity shards
 *   - final partial stripe of t bytes -> six shares of ceil(t/4) bytes
 *     (no zero-fill stored; manifest records the exact length)
 *   - GF(2^8), polynomial 0x11D, systematic Vandermonde matrix
 *     (same construction as the reed-solomon-erasure crate)
 *   - SHA-256 per stripe and per shard; bad shares are discarded, not trusted
 *
 * Layout of an encoded directory:
 *   DIR/manifest   text, see write_manifest()
 *   DIR/shard.0-5  shard i of every stripe, concatenated in stripe order
 */
#include <errno.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

#define DATA_SHARDS   4
#define PARITY_SHARDS 2
#define TOTAL_SHARDS  (DATA_SHARDS + PARITY_SHARDS)
#define BLOCK_SIZE    (256 * 1024)
#define STRIPE_SIZE   (DATA_SHARDS * BLOCK_SIZE)
#define MAGIC         "REDTAILX 1"

static void die(const char *msg)
{
	fprintf(stderr, "redtail: %s%s%s\n", msg, errno ? ": " : "",
		errno ? strerror(errno) : "");
	exit(1);
}

/* ---------------------------------------------------------------- SHA-256 */

struct sha256 {
	uint32_t h[8];
	uint64_t len;
	uint8_t buf[64];
	size_t n;
};

static const uint32_t K[64] = {
	0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1,
	0x923f82a4, 0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
	0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786,
	0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
	0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147,
	0x06ca6351, 0x14292967, 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
	0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b,
	0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
	0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a,
	0x5b9cca4f, 0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
	0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
};

#define ROR(x, n) (((x) >> (n)) | ((x) << (32 - (n))))

static void sha256_block(struct sha256 *s, const uint8_t *p)
{
	uint32_t w[64], a, b, c, d, e, f, g, h, t1, t2;
	int i;

	for (i = 0; i < 16; i++)
		w[i] = (uint32_t)p[4 * i] << 24 | (uint32_t)p[4 * i + 1] << 16 |
		       (uint32_t)p[4 * i + 2] << 8 | p[4 * i + 3];
	for (; i < 64; i++)
		w[i] = (ROR(w[i - 2], 17) ^ ROR(w[i - 2], 19) ^ (w[i - 2] >> 10)) +
		       w[i - 7] +
		       (ROR(w[i - 15], 7) ^ ROR(w[i - 15], 18) ^ (w[i - 15] >> 3)) +
		       w[i - 16];
	a = s->h[0]; b = s->h[1]; c = s->h[2]; d = s->h[3];
	e = s->h[4]; f = s->h[5]; g = s->h[6]; h = s->h[7];
	for (i = 0; i < 64; i++) {
		t1 = h + (ROR(e, 6) ^ ROR(e, 11) ^ ROR(e, 25)) +
		     ((e & f) ^ (~e & g)) + K[i] + w[i];
		t2 = (ROR(a, 2) ^ ROR(a, 13) ^ ROR(a, 22)) +
		     ((a & b) ^ (a & c) ^ (b & c));
		h = g; g = f; f = e; e = d + t1;
		d = c; c = b; b = a; a = t1 + t2;
	}
	s->h[0] += a; s->h[1] += b; s->h[2] += c; s->h[3] += d;
	s->h[4] += e; s->h[5] += f; s->h[6] += g; s->h[7] += h;
}

static void sha256_init(struct sha256 *s)
{
	static const uint32_t iv[8] = {
		0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
		0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19,
	};
	memcpy(s->h, iv, sizeof(iv));
	s->len = 0;
	s->n = 0;
}

static void sha256_update(struct sha256 *s, const uint8_t *p, size_t len)
{
	s->len += len;
	while (len) {
		size_t take = 64 - s->n < len ? 64 - s->n : len;

		memcpy(s->buf + s->n, p, take);
		s->n += take;
		p += take;
		len -= take;
		if (s->n == 64) {
			sha256_block(s, s->buf);
			s->n = 0;
		}
	}
}

static void sha256_final(struct sha256 *s, uint8_t out[32])
{
	uint64_t bits = s->len * 8;
	uint8_t pad = 0x80, zero = 0, lenbe[8];
	int i;

	sha256_update(s, &pad, 1);
	while (s->n != 56)
		sha256_update(s, &zero, 1);
	for (i = 0; i < 8; i++)
		lenbe[i] = (uint8_t)(bits >> (56 - 8 * i));
	sha256_update(s, lenbe, 8);
	for (i = 0; i < 32; i++)
		out[i] = (uint8_t)(s->h[i / 4] >> (24 - 8 * (i % 4)));
}

static void sha256(const uint8_t *p, size_t len, uint8_t out[32])
{
	struct sha256 s;

	sha256_init(&s);
	sha256_update(&s, p, len);
	sha256_final(&s, out);
}


/* --------------------------------------------------------------- GF(2^8) */

static uint8_t gf_exp[510], gf_log[256];

static void gf_init(void)
{
	unsigned x = 1;
	int i;

	for (i = 0; i < 255; i++) {
		gf_exp[i] = gf_exp[i + 255] = (uint8_t)x;
		gf_log[x] = (uint8_t)i;
		x <<= 1;
		if (x & 0x100)
			x ^= 0x11d;
	}
}

static uint8_t gf_mul(uint8_t a, uint8_t b)
{
	return a && b ? gf_exp[gf_log[a] + gf_log[b]] : 0;
}

static uint8_t gf_div(uint8_t a, uint8_t b)
{
	return a ? gf_exp[gf_log[a] + 255 - gf_log[b]] : 0;
}

static uint8_t gf_pow(uint8_t a, int n)
{
	if (n == 0)
		return 1;
	if (a == 0)
		return 0;
	return gf_exp[(gf_log[a] * n) % 255];
}

/* Invert a DATA_SHARDS x DATA_SHARDS matrix in place. Returns -1 if singular. */
static int gf_invert(uint8_t m[DATA_SHARDS][DATA_SHARDS])
{
	uint8_t a[DATA_SHARDS][2 * DATA_SHARDS];
	int r, c, k;

	for (r = 0; r < DATA_SHARDS; r++)
		for (c = 0; c < DATA_SHARDS; c++) {
			a[r][c] = m[r][c];
			a[r][c + DATA_SHARDS] = r == c;
		}
	for (c = 0; c < DATA_SHARDS; c++) {
		for (r = c; r < DATA_SHARDS && !a[r][c]; r++)
			;
		if (r == DATA_SHARDS)
			return -1;
		if (r != c)
			for (k = 0; k < 2 * DATA_SHARDS; k++) {
				uint8_t t = a[r][k];

				a[r][k] = a[c][k];
				a[c][k] = t;
			}
		uint8_t piv = a[c][c];

		for (k = 0; k < 2 * DATA_SHARDS; k++)
			a[c][k] = gf_div(a[c][k], piv);
		for (r = 0; r < DATA_SHARDS; r++) {
			uint8_t f = a[r][c];

			if (r == c || !f)
				continue;
			for (k = 0; k < 2 * DATA_SHARDS; k++)
				a[r][k] ^= gf_mul(f, a[c][k]);
		}
	}
	for (r = 0; r < DATA_SHARDS; r++)
		for (c = 0; c < DATA_SHARDS; c++)
			m[r][c] = a[r][c + DATA_SHARDS];
	return 0;
}

/* Systematic encoding matrix: Vandermonde(total x data) * inverse(top square). */
static uint8_t enc[TOTAL_SHARDS][DATA_SHARDS];

static void build_matrix(void)
{
	uint8_t vm[TOTAL_SHARDS][DATA_SHARDS], top[DATA_SHARDS][DATA_SHARDS];
	int r, c, k;

	for (r = 0; r < TOTAL_SHARDS; r++)
		for (c = 0; c < DATA_SHARDS; c++)
			vm[r][c] = gf_pow((uint8_t)r, c);
	memcpy(top, vm, sizeof(top));
	if (gf_invert(top))
		die("internal: singular Vandermonde matrix");
	for (r = 0; r < TOTAL_SHARDS; r++)
		for (c = 0; c < DATA_SHARDS; c++) {
			uint8_t v = 0;

			for (k = 0; k < DATA_SHARDS; k++)
				v ^= gf_mul(vm[r][k], top[k][c]);
			enc[r][c] = v;
		}
}

/* ------------------------------------------------------------ stripe I/O */

struct stripe {
	size_t len;                       /* original bytes in this stripe */
	size_t share_len;                 /* ceil(len / 4) */
	uint8_t hash[32];                 /* SHA-256 of original bytes */
	uint8_t shard_hash[TOTAL_SHARDS][32];
};

static uint8_t *shards[TOTAL_SHARDS];     /* each BLOCK_SIZE bytes */

static void encode_stripe(const uint8_t *data, struct stripe *st)
{
	size_t L = (st->len + DATA_SHARDS - 1) / DATA_SHARDS, i, off;
	int s, c;

	st->share_len = L;
	sha256(data, st->len, st->hash);
	for (s = 0; s < DATA_SHARDS; s++) {
		memset(shards[s], 0, L);
		off = (size_t)s * L;
		if (off < st->len)
			memcpy(shards[s], data + off,
			       st->len - off < L ? st->len - off : L);
	}
	for (s = DATA_SHARDS; s < TOTAL_SHARDS; s++)
		for (i = 0; i < L; i++) {
			uint8_t v = 0;

			for (c = 0; c < DATA_SHARDS; c++)
				v ^= gf_mul(enc[s][c], shards[c][i]);
			shards[s][i] = v;
		}
	for (s = 0; s < TOTAL_SHARDS; s++)
		sha256(shards[s], L, st->shard_hash[s]);
}

/*
 * Rebuild data shards 0-3 from any 4 good shards in shards[] (good[] marks
 * which are present and hash-verified). Returns -1 if fewer than 4 are good.
 */
static int reconstruct_stripe(const struct stripe *st, const int good[TOTAL_SHARDS])
{
	uint8_t m[DATA_SHARDS][DATA_SHARDS];
	int rows[DATA_SHARDS], n = 0, s, r, c;
	size_t i, L = st->share_len;
	static uint8_t tmp[DATA_SHARDS][BLOCK_SIZE];

	for (s = 0; s < TOTAL_SHARDS && n < DATA_SHARDS; s++)
		if (good[s])
			rows[n++] = s;
	if (n < DATA_SHARDS)
		return -1;
	if (rows[DATA_SHARDS - 1] == DATA_SHARDS - 1)
		return 0;                 /* all data shards intact */
	for (r = 0; r < DATA_SHARDS; r++)
		for (c = 0; c < DATA_SHARDS; c++)
			m[r][c] = enc[rows[r]][c];
	if (gf_invert(m))
		return -1;
	for (r = 0; r < DATA_SHARDS; r++)
		for (i = 0; i < L; i++) {
			uint8_t v = 0;

			for (c = 0; c < DATA_SHARDS; c++)
				v ^= gf_mul(m[r][c], shards[rows[c]][i]);
			tmp[r][i] = v;
		}
	for (r = 0; r < DATA_SHARDS; r++)
		memcpy(shards[r], tmp[r], L);
	return 0;
}

/* -------------------------------------------------------------- manifest */

static char *path(const char *dir, const char *name)
{
	static char buf[4096];

	if ((size_t)snprintf(buf, sizeof(buf), "%s/%s", dir, name) >= sizeof(buf))
		die("path too long");
	return buf;
}

static char *shard_path(const char *dir, int s)
{
	char name[16];

	snprintf(name, sizeof(name), "shard.%d", s);
	return path(dir, name);
}

/*
 * Slim binary manifest (little-endian):
 *   magic "RTX2"            4 bytes
 *   htrunc                  1 byte   per-hash stored length (HTRUNC)
 *   total_len               8 bytes  whole file size
 *   count                   8 bytes  stripe count
 *   file_hash               32 bytes full SHA-256 of the file
 *   per stripe:             7 * htrunc bytes
 *       stripe_hash[htrunc]           left bytes of the stripe's SHA-256
 *       shard_hash[6][htrunc]         left bytes of each shard's SHA-256
 *
 * Per-stripe length is NOT stored: every stripe is STRIPE_SIZE except the
 * last, which is total_len - (count-1)*STRIPE_SIZE. Hashes are left-truncated
 * (leftmost HTRUNC bytes) — enough to pin which shard is bad; the full
 * file_hash still guarantees end-to-end integrity.
 */
#define HTRUNC 8

static void put_le(FILE *f, uint64_t v, int n)
{
	int i;

	for (i = 0; i < n; i++)
		fputc((int)(v >> (8 * i)) & 0xff, f);
}

static uint64_t get_le(FILE *f, int n)
{
	uint64_t v = 0;
	int i, c;

	for (i = 0; i < n; i++) {
		if ((c = fgetc(f)) == EOF)
			die("short manifest");
		v |= (uint64_t)(c & 0xff) << (8 * i);
	}
	return v;
}

static void write_manifest(const char *dir, uint64_t total, const uint8_t fhash[32],
			   const struct stripe *st, size_t count)
{
	FILE *fm = fopen(path(dir, "manifest"), "wb");
	size_t n;
	int s;

	if (!fm)
		die("cannot create manifest");
	fwrite("RTX2", 1, 4, fm);
	fputc(HTRUNC, fm);
	put_le(fm, total, 8);
	put_le(fm, count, 8);
	fwrite(fhash, 1, 32, fm);
	for (n = 0; n < count; n++) {
		fwrite(st[n].hash, 1, HTRUNC, fm);
		for (s = 0; s < TOTAL_SHARDS; s++)
			fwrite(st[n].shard_hash[s], 1, HTRUNC, fm);
	}
	if (fclose(fm))
		die("write failed");
}

static struct stripe *read_manifest(const char *dir, uint64_t *flen,
				    uint8_t fhash[32], size_t *count)
{
	FILE *f = fopen(path(dir, "manifest"), "rb");
	char magic[4];
	struct stripe *st;
	uint64_t total, n;
	size_t i, left;
	int s, htrunc;

	if (!f)
		die("cannot open manifest");
	if (fread(magic, 1, 4, f) != 4 || memcmp(magic, "RTX2", 4))
		die("not a RedTail-X manifest");
	if ((htrunc = fgetc(f)) < 1 || htrunc > 32)
		die("bad manifest hash length");
	total = get_le(f, 8);
	n = get_le(f, 8);
	if (fread(fhash, 1, 32, f) != 32)
		die("short manifest");
	*flen = total;
	st = calloc(n ? (size_t)n : 1, sizeof(*st));
	if (!st)
		die("out of memory");
	left = (size_t)total;
	for (i = 0; i < n; i++) {
		st[i].len = left < STRIPE_SIZE ? left : STRIPE_SIZE;
		st[i].share_len = (st[i].len + DATA_SHARDS - 1) / DATA_SHARDS;
		left -= st[i].len;
		if (fread(st[i].hash, 1, (size_t)htrunc, f) != (size_t)htrunc)
			die("short manifest");
		for (s = 0; s < TOTAL_SHARDS; s++)
			if (fread(st[i].shard_hash[s], 1, (size_t)htrunc, f) != (size_t)htrunc)
				die("short manifest");
	}
	fclose(f);
	*count = (size_t)n;
	return st;
}

/* -------------------------------------------------------------- commands */

static int cmd_encode(const char *in, const char *dir)
{
	FILE *fi = fopen(in, "rb"), *fo[TOTAL_SHARDS];
	uint8_t *data = malloc(STRIPE_SIZE), fhash[32];
	struct sha256 fs;
	struct stripe *st = NULL;
	size_t n, count = 0, cap = 0;
	uint64_t total = 0;
	int s;

	if (!fi)
		die("cannot open input");
	if (!data)
		die("out of memory");
	if (mkdir(dir, 0755) && errno != EEXIST)
		die("cannot create output directory");
	errno = 0;
	for (s = 0; s < TOTAL_SHARDS; s++)
		if (!(fo[s] = fopen(shard_path(dir, s), "wb")))
			die("cannot create shard file");
	sha256_init(&fs);
	while ((n = fread(data, 1, STRIPE_SIZE, fi)) > 0) {
		if (count == cap) {
			cap = cap ? cap * 2 : 64;
			st = realloc(st, cap * sizeof(*st));
			if (!st)
				die("out of memory");
		}
		st[count].len = n;
		encode_stripe(data, &st[count]);
		for (s = 0; s < TOTAL_SHARDS; s++)
			if (fwrite(shards[s], 1, st[count].share_len, fo[s]) !=
			    st[count].share_len)
				die("write failed");
		sha256_update(&fs, data, n);
		total += n;
		count++;
	}
	if (ferror(fi))
		die("read failed");
	sha256_final(&fs, fhash);
	for (s = 0; s < TOTAL_SHARDS; s++)
		if (fclose(fo[s]))
			die("write failed");

	write_manifest(dir, total, fhash, st, count);
	fclose(fi);
	printf("encoded %llu bytes in %zu stripes -> %s\n",
	       (unsigned long long)total, count, dir);
	free(st);
	free(data);
	return 0;
}

/* Shared by decode (out != NULL) and verify (out == NULL). */
static int cmd_decode(const char *dir, const char *out)
{
	FILE *fi[TOTAL_SHARDS], *fo = NULL;
	struct stripe *st;
	size_t count, i;
	uint64_t flen, done = 0;
	long offset = 0;
	uint8_t fhash[32], h[32];
	struct sha256 fs;
	int s, good[TOTAL_SHARDS], bad_total = 0, repaired = 0;
	char tmp[4096];

	st = read_manifest(dir, &flen, fhash, &count);
	for (s = 0; s < TOTAL_SHARDS; s++)
		fi[s] = fopen(shard_path(dir, s), "rb");   /* missing = erased */
	if (out) {
		if ((size_t)snprintf(tmp, sizeof(tmp), "%s.redtail-tmp", out) >= sizeof(tmp))
			die("path too long");
		if (!(fo = fopen(tmp, "wb")))
			die("cannot create output");
	}
	sha256_init(&fs);
	for (i = 0; i < count; i++) {
		int ngood = 0;

		for (s = 0; s < TOTAL_SHARDS; s++) {
			good[s] = 0;
			if (fi[s] && fread(shards[s], 1, st[i].share_len, fi[s]) ==
				     st[i].share_len) {
				sha256(shards[s], st[i].share_len, h);
				good[s] = !memcmp(h, st[i].shard_hash[s], HTRUNC);
			}
			bad_total += !good[s];
			ngood += good[s];
		}
		if (ngood < TOTAL_SHARDS)
			repaired++;
		if (reconstruct_stripe(&st[i], good)) {
			fprintf(stderr, "redtail: stripe %zu: only %d of 6 shards good, need 4\n",
				i, ngood);
			if (fo) {
				fclose(fo);
				unlink(tmp);
			}
			return 1;
		}
		/* concatenate data shards, truncate to original length */
		struct sha256 ss;
		size_t left = st[i].len;

		sha256_init(&ss);
		for (s = 0; s < DATA_SHARDS && left; s++) {
			size_t take = left < st[i].share_len ? left : st[i].share_len;

			sha256_update(&ss, shards[s], take);
			sha256_update(&fs, shards[s], take);
			if (fo && fwrite(shards[s], 1, take, fo) != take)
				die("write failed");
			left -= take;
		}
		sha256_final(&ss, h);
		if (memcmp(h, st[i].hash, HTRUNC)) {
			fprintf(stderr, "redtail: stripe %zu: hash mismatch after rebuild\n", i);
			return 1;
		}
		done += st[i].len;
		/* a short or failed read must not shift later stripes */
		offset += (long)st[i].share_len;
		for (s = 0; s < TOTAL_SHARDS; s++)
			if (fi[s] && fseek(fi[s], offset, SEEK_SET))
				fi[s] = NULL;
	}
	sha256_final(&fs, h);
	if (done != flen || memcmp(h, fhash, 32)) {
		fprintf(stderr, "redtail: whole-file hash mismatch\n");
		if (fo) {
			fclose(fo);
			unlink(tmp);
		}
		return 1;
	}
	for (s = 0; s < TOTAL_SHARDS; s++)
		if (fi[s])
			fclose(fi[s]);
	if (fo) {
		if (fclose(fo) || rename(tmp, out))
			die("cannot write output");
		printf("decoded %llu bytes -> %s", (unsigned long long)done, out);
	} else {
		printf("ok: %llu bytes, %zu stripes", (unsigned long long)done, count);
	}
	if (bad_total)
		printf(" (%d bad/missing shares in %zu stripes, recovered)", bad_total,
		       (size_t)repaired);
	putchar('\n');
	free(st);
	return 0;
}

static void usage(void)
{
	fputs("usage: redtail encode <file> <dir>   split into 4+2 shares\n"
	      "       redtail decode <dir> <file>   rebuild (any 4 of 6 shares)\n"
	      "       redtail verify <dir>          check shares, rebuild in memory\n",
	      stderr);
	exit(2);
}

int main(int argc, char **argv)
{
	int s;

	gf_init();
	build_matrix();
	for (s = 0; s < TOTAL_SHARDS; s++)
		if (!(shards[s] = malloc(BLOCK_SIZE)))
			die("out of memory");
	errno = 0;
	if (argc == 4 && !strcmp(argv[1], "encode"))
		return cmd_encode(argv[2], argv[3]);
	if (argc == 4 && !strcmp(argv[1], "decode"))
		return cmd_decode(argv[2], argv[3]);
	if (argc == 3 && !strcmp(argv[1], "verify"))
		return cmd_decode(argv[2], NULL);
	usage();
	return 2;
}
