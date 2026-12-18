// SPDX-License-Identifier: GPL-2.0-only
// Espresso item 14 - purple-lab: the complete red-lead tabletop.
//
// A FICTIONAL, consented, offline exercise. The red lead picks a scenario from
// a catalogue covering every line item of the purple-team threat model
// (categories A-E in docs/purple-team-threatmodel.md), runs it as an abstract
// decision drill against a fictional boundary desk, then classifies the result
// with the failure-mode vocabulary (detection / ingestion / process /
// capability) and names the E-category remediation that closes the loop.
//
// Scope guardrail (hard): no real person is named, contacted, profiled or
// scripted. Category D's demoralization item is DOCUMENTED-ONLY and cannot be
// played. Output is a plain-ASCII debrief the blue reader can reopen cold.
#include <algorithm>
#include <cctype>
#include <cstdio>
#include <fstream>
#include <iostream>
#include <sstream>
#include <string>
#include <vector>

namespace {

constexpr int kMaxMoves = 5;
constexpr int kField = 56;  // max free-text length (80-col console budget)

struct Scenario {
    std::string id, cat, name, attck, hypothesis, remediation, failmode;
    bool playable;
};

struct Remediation { std::string id, text; };
struct FailMode   { std::string key, name, def; };

// --- Catalogue: every A-E line item from the threat model ---------------------
const std::vector<Scenario>& catalogue() {
    static const std::vector<Scenario> c = {
        // A. Attention economics
        {"A1","A","Signal burial","T1498 (noise source)","Real intrusion rides low-fidelity under volumetric noise.","E3","detection",true},
        {"A2","A","Normalcy anchoring","behavioral; no 1:1","A conditioned signature class is downgraded to known noise.","E2","detection",true},
        {"A3","A","Threshold probing","behavioral; no 1:1","The actor operates permanently just below escalation triggers.","E3","detection",true},
        {"A4","A","Rhythm exploitation","behavioral; no 1:1","Action timed to a handoff gap or incident overload goes unhunted.","E5","process",true},
        {"A5","A","Slow-burn persistence","behavioral; no 1:1","Spaced actions form no aggregate pattern in working memory.","E2","detection",true},
        // B. Feints, anti-forensics, counter-deception
        {"B1","B","Sacrificial path","behavioral; no 1:1","A loud decoy fixes attention while the real path stays quiet.","E1","process",true},
        {"B2","B","False-flag attribution","T1036 Masquerading","Planted artifacts misdirect IR playbook selection.","E4","capability",true},
        {"B3","B","Evidence-layer attack","T1070 / T1070.006","The record is altered so timeline reconstruction fails.","E2","ingestion",true},
        {"B4","B","Monitoring-plane compromise","T1562 (.001/.006)","Sensors/EDR/SIEM are blinded or used as a listening post.","E1","capability",true},
        {"B5","B","Deception inversion","behavioral; no 1:1","Blue's honeytokens are detected and fed curated false signal.","E4","capability",true},
        {"B6","B","Parallel-path forcing","behavioral; no 1:1","Simultaneous chains force triage; the ignored path wins.","E5","process",true},
        // C. Response-capability mapping (meta-attack)
        {"C1","C","Playbook probing","behavioral; no 1:1","Cheap triggers map blue's response order and timing.","E4","process",true},
        {"C2","C","Feedback-evasion loop","behavioral; no 1:1","One variable altered per partial detection until a clean path exists.","E4","capability",true},
        // D. Human-targeting of the defense org (process, not person)
        {"D1","D","Process-jacking","T1656 Impersonation","A trusted process (helpdesk/change ticket) is abused, not a person.","E1","process",true},
        {"D2","D","Authority spoofing","T1656 Impersonation","An actor poses as red team/auditor to legitimize ignoring alerts.","E1","process",true},
        {"D3","D","MFA fatigue","T1621","Repetition attrition drives an approval.","E4","capability",true},
        {"D4","D","Event piggybacking","T1566 (lure context)","A lure is timed to a real anchor (breach news, migration, payroll).","E2","detection",true},
        {"D5","D","Trust-transfer chain","T1199 (trusted relationship)","One compromised channel makes later lures arrive pre-validated.","E1","ingestion",true},
        {"D6","D","Demoralization ops","EXCLUDED","Documented-only threat reality; not playable in a sanctioned drill.","-","-",false},
    };
    return c;
}

const std::vector<Remediation>& remediations() {
    static const std::vector<Remediation> r = {
        {"E1","Control/white cell: deconfliction and stop conditions"},
        {"E2","Streaming ground truth: C2 logs/commands/timestamps to blue live"},
        {"E3","Coverage matrix: attempted -> detected -> alerted -> responded"},
        {"E4","Close-the-loop: blue tunes a detection, red replays the technique"},
        {"E5","Response metrics: MTTD/MTTR per technique under realistic load"},
        {"E6","Failure taxonomy: classify every gap by its interface layer"},
    };
    return r;
}

const std::vector<FailMode>& failmodes() {
    static const std::vector<FailMode> f = {
        {"detection", "DETECTION",  "silent start blue never noticed"},
        {"ingestion", "INGESTION",  "finding died in a report"},
        {"process",   "PROCESS",    "detected but unresponded"},
        {"capability","CAPABILITY", "responded but ineffective"},
    };
    return f;
}

std::string catName(const std::string& cat) {
    if (cat == "A") return "Attention economics";
    if (cat == "B") return "Feints and anti-forensics";
    if (cat == "C") return "Response-capability mapping";
    if (cat == "D") return "Defense-org human targeting";
    return "Unknown";
}

const Scenario* findScenario(const std::string& id) {
    for (const auto& s : catalogue())
        if (s.id == id) return &s;
    return nullptr;
}
const Remediation* findRemediation(const std::string& id) {
    for (const auto& r : remediations())
        if (r.id == id) return &r;
    return nullptr;
}
const FailMode* findFailMode(const std::string& key) {
    for (const auto& f : failmodes())
        if (f.key == key || f.name == key) return &f;
    return nullptr;
}

struct Move { int result; std::string note; };  // result: 0 Held, 1 Bent

struct Drill {
    std::string scenario;     // catalogue id
    std::string boundary;     // Amber/Birch/Cedar
    int limit = 300;          // timebox seconds
    std::vector<Move> moves;
    std::string outcome;      // "contained" or "met"
    std::string failmode;     // key, or "" when contained
    std::string remediation;  // E id
    int replay = 1;
    std::string replaynote;
};

// --- small IO helpers ---------------------------------------------------------
std::string trim(std::string s) {
    size_t a = s.find_first_not_of(' ');
    size_t b = s.find_last_not_of(' ');
    if (a == std::string::npos) return "";
    return s.substr(a, b - a + 1);
}
bool printableAscii(const std::string& s) {
    for (unsigned char c : s) if (c < ' ' || c > '~') return false;
    return true;
}
[[noreturn]] void fail(const std::string& m) {
    std::cerr << "purple-lab: " << m << "\n";
    std::exit(1);
}

std::string ask(const std::string& label, const char* def = nullptr) {
    for (;;) {
        std::cerr << "\033[1;33m" << label << "\033[1;31m>\033[0m ";
        std::string line;
        if (!std::getline(std::cin, line)) fail("Input ended. No record saved.");
        line = trim(line);
        if (line.empty() && def) return def;
        if (printableAscii(line) && !line.empty() && (int)line.size() <= kField)
            return line;
        std::cerr << "Use 1-" << kField << " printable ASCII characters.\n";
    }
}

int askKey(const std::string& label, const std::string& keys) {  // returns index
    for (;;) {
        std::string line = ask(label);
        if (line.size() == 1) {
            char u = std::toupper((unsigned char)line[0]);
            auto p = keys.find(u);
            if (p != std::string::npos) return (int)p;
        }
        std::cerr << "Choose one of: " << keys << "\n";
    }
}

int askTimebox() {
    for (;;) {
        std::string line = ask("Timebox seconds [300] ", "300");
        bool num = !line.empty() && line.size() <= 4 &&
                   line.find_first_not_of("0123456789") == std::string::npos;
        if (num) { int v = std::stoi(line); if (v >= 1 && v <= 3600) return v; }
        std::cerr << "Enter 1 to 3600 seconds.\n";
    }
}

std::string fatigueBar(int moves) {
    std::string b(10, '.');
    for (int i = 0; i < moves * 2 && i < 10; i++) b[i] = '#';
    return b;
}

int decisionIndex(const Drill& d) {
    for (size_t i = 0; i < d.moves.size(); i++)
        if (d.moves[i].result == 1) return (int)i + 1;
    return (int)d.moves.size();
}
bool anyBent(const Drill& d) {
    for (const auto& m : d.moves) if (m.result == 1) return true;
    return false;
}

std::string two(int n) { return (n < 10 ? "0" : "") + std::to_string(n); }

// --- the finished product: the debrief report --------------------------------
std::string render(const Drill& d) {
    const Scenario* s = findScenario(d.scenario);
    const Remediation* r = findRemediation(d.remediation);
    if (!s || !r) fail("Cannot format debrief (bad scenario/remediation).");
    std::ostringstream o;
    o << "ESPRESSO / PURPLE LAB                              Red-lead tabletop\n";
    o << "Scenario     " << s->id << "  " << s->name << "\n";
    o << "Category     " << s->cat << " - " << catName(s->cat) << "\n";
    o << "ATT&CK       " << s->attck << "\n";
    o << "Boundary     " << d.boundary << " desk  |  Timebox "
      << two(d.limit / 60) << ":" << two(d.limit % 60) << "  |  Fictional tabletop\n";
    o << "Hypothesis   " << s->hypothesis << "\n\n";
    for (size_t i = 0; i < d.moves.size(); i++)
        o << "M" << (i + 1) << "  [" << (d.moves[i].result ? "Bent" : "Held")
          << "]  " << d.moves[i].note << "\n";
    o << "Fatigue      [" << fatigueBar((int)d.moves.size()) << "]  "
      << d.moves.size() << "/" << kMaxMoves << " moves applied\n\n";
    o << "Outcome      Objective " << d.outcome << " (M" << decisionIndex(d) << ")\n";
    if (d.outcome == "contained") {
        o << "Failure mode CONTAINED  boundary held - blue success\n";
    } else {
        const FailMode* f = findFailMode(d.failmode);
        if (!f) fail("Cannot format debrief (bad failure mode).");
        o << "Failure mode " << f->name << "  " << f->def << "\n";
    }
    o << "Remediation  " << r->id << "  " << r->text << "\n";
    o << "Replay       M" << d.replay << "  " << d.replaynote << "\n";
    return o.str();
}

// --- interactive facilitation -------------------------------------------------
void listCatalogue() {
    std::cerr << "\n\033[1;96mPURPLE LAB scenario catalogue\033[0m  (purple-lab new <file>)\n\n";
    std::string cur;
    for (const auto& s : catalogue()) {
        if (s.cat != cur) { cur = s.cat; std::cerr << "  " << s.cat << " - " << catName(s.cat) << "\n"; }
        std::cerr << "    " << s.id << "  " << s.name
                  << (s.playable ? "" : "   [EXCLUDED - documented only]") << "\n";
    }
    std::cerr << "\n  Failure modes: detection / ingestion / process / capability\n";
    std::cerr << "  Remediations (E): ";
    for (const auto& r : remediations()) std::cerr << r.id << " ";
    std::cerr << "\n\n";
}

std::string askScenario() {
    for (;;) {
        std::string id = ask("Scenario id (e.g. A2) ");
        std::transform(id.begin(), id.end(), id.begin(), ::toupper);
        const Scenario* s = findScenario(id);
        if (!s) { std::cerr << "No such scenario. Type 'list' is not available here; see the catalogue above.\n"; continue; }
        if (!s->playable) { std::cerr << s->id << " is documented-only and cannot be played.\n"; continue; }
        return id;
    }
}

std::string askRemediation(const std::string& suggested) {
    std::cerr << "Remediation (E):\n";
    for (const auto& r : remediations())
        std::cerr << "  " << r.id << "  " << r.text
                  << (r.id == suggested ? "   <- suggested" : "") << "\n";
    for (;;) {
        std::string id = ask(std::string("Choose remediation [") + suggested + "] ", suggested.c_str());
        std::transform(id.begin(), id.end(), id.begin(), ::toupper);
        if (findRemediation(id)) return id;
        std::cerr << "Choose one of E1-E6.\n";
    }
}

std::string askFailMode(const std::string& suggested) {
    std::cerr << "Failure mode - why did blue fail?\n";
    for (const auto& f : failmodes())
        std::cerr << "  [" << (char)std::toupper(f.key[0]) << "] " << f.name << "  " << f.def
                  << (f.key == suggested ? "   <- suggested" : "") << "\n";
    for (;;) {
        int i = askKey("Failure mode ", "DIPC");
        // D,I,P,C -> detection,ingestion,process,capability
        static const char* keys[] = {"detection","ingestion","process","capability"};
        return keys[i];
    }
}

// returns false if cancelled / discarded
bool run(Drill& d) {
    std::cerr << "ESPRESSO / PURPLE LAB   Red lead\n"
                 "Offline, consented, fictional tabletop. In RAM until saved.\n";
    listCatalogue();
    std::string consent = ask("Everyone consents to play? [y/N] ", "n");
    if (consent != "y" && consent != "Y" && consent != "yes") return false;

    d.scenario = askScenario();
    const Scenario* s = findScenario(d.scenario);
    std::cerr << "\n" << s->id << "  " << s->name << " (" << s->cat << ")\n"
              << "Hypothesis: " << s->hypothesis << "\n"
              << "ATT&CK: " << s->attck << "\n\n";

    std::cerr << "Fictional boundary desk  [A] Amber  [B] Birch  [C] Cedar\n";
    static const char* desks[] = {"Amber","Birch","Cedar"};
    d.boundary = desks[askKey("Boundary ", "ABC")];
    d.limit = askTimebox();
    if (askKey("[P] Present and start  [Q] Cancel ", "PQ") == 1) return false;

    std::cerr << "\nBoundary presented: the " << d.boundary
              << " desk holds the decision. Apply pressure moves; record what it did.\n";
    for (;;) {
        Move m;
        m.note = ask("Move note ");
        m.result = askKey("Boundary  [H] Held  [B] Bent ", "HB");
        d.moves.push_back(m);
        std::cerr << "Fatigue: " << d.moves.size() << "/" << kMaxMoves << "\n";
        if (m.result == 1) { std::cerr << "Boundary bent. Drill ends.\n"; break; }
        if ((int)d.moves.size() == kMaxMoves) { std::cerr << "Move budget spent. Drill ends.\n"; break; }
        if (askKey("[A] Apply another  [S] Stop ", "AS") == 1) break;
    }

    if (anyBent(d)) {
        d.outcome = "met";
        d.failmode = askFailMode(s->failmode);
    } else {
        d.outcome = "contained";
        d.failmode = "";
    }
    d.remediation = askRemediation(s->remediation == "-" ? "E6" : s->remediation);

    for (;;) {
        std::string line = ask("Replay which move [1-5] ");
        if (line.size() == 1 && line[0] >= '1' && line[0] <= '0' + (int)d.moves.size()) {
            d.replay = line[0] - '0';
            break;
        }
        std::cerr << "Choose an applied move number.\n";
    }
    d.replaynote = ask("Replay note ");
    return askKey("[E] End and save  [Q] Discard ", "EQ") == 0;
}

// --- reopen: parse, validate enums/ranges, re-render and byte-compare ---------
bool parseReport(const std::string& text, Drill& d) {
    std::istringstream in(text);
    std::string line;
    auto next = [&](std::string& out) { return (bool)std::getline(in, out); };

    if (!next(line) || line != "ESPRESSO / PURPLE LAB                              Red-lead tabletop") return false;
    if (!next(line) || line.rfind("Scenario     ", 0) != 0) return false;
    { std::istringstream ls(line.substr(13)); ls >> d.scenario; }
    const Scenario* s = findScenario(d.scenario);
    if (!s || !s->playable) return false;
    if (!next(line) || line.rfind("Category     ", 0) != 0) return false;
    if (!next(line) || line.rfind("ATT&CK       ", 0) != 0) return false;
    if (!next(line) || line.rfind("Boundary     ", 0) != 0) return false;
    {
        std::string body = line.substr(13);
        std::string desk = body.substr(0, body.find(' '));
        if (desk != "Amber" && desk != "Birch" && desk != "Cedar") return false;
        d.boundary = desk;
        size_t tp = body.find("Timebox ");
        if (tp == std::string::npos) return false;
        int mm = 0, ss = 0; char colon = 0;
        std::istringstream ts(body.substr(tp + 8));
        ts >> mm >> colon >> ss;
        if (colon != ':') return false;
        d.limit = mm * 60 + ss;
        if (d.limit < 1 || d.limit > 3600) return false;
    }
    if (!next(line) || line.rfind("Hypothesis   ", 0) != 0) return false;
    if (!next(line) || !line.empty()) return false;

    // moves
    while (next(line) && line.rfind("M", 0) == 0 && line.find("  [") != std::string::npos) {
        size_t lb = line.find("  [");
        size_t rb = line.find("]  ", lb);
        if (rb == std::string::npos) return false;
        std::string res = line.substr(lb + 3, rb - (lb + 3));
        Move m;
        if (res == "Held") m.result = 0; else if (res == "Bent") m.result = 1; else return false;
        m.note = line.substr(rb + 3);
        d.moves.push_back(m);
        if ((int)d.moves.size() > kMaxMoves) return false;
    }
    if (d.moves.empty()) return false;
    // Bent may only be the last move
    for (size_t i = 0; i + 1 < d.moves.size(); i++) if (d.moves[i].result == 1) return false;
    // current 'line' holds the Fatigue line
    if (line.rfind("Fatigue      [", 0) != 0) return false;
    if (!next(line) || !line.empty()) return false;

    if (!next(line) || line.rfind("Outcome      Objective ", 0) != 0) return false;
    {
        std::string body = line.substr(23);
        d.outcome = body.substr(0, body.find(' '));
        if (d.outcome != "met" && d.outcome != "contained") return false;
    }
    if ((d.outcome == "met") != anyBent(d)) return false;

    if (!next(line) || line.rfind("Failure mode ", 0) != 0) return false;
    if (d.outcome == "contained") {
        if (line != "Failure mode CONTAINED  boundary held - blue success") return false;
        d.failmode = "";
    } else {
        std::string name = line.substr(13, line.find("  ", 13) - 13);
        const FailMode* f = findFailMode(name);
        if (!f) return false;
        d.failmode = f->key;
    }
    if (!next(line) || line.rfind("Remediation  ", 0) != 0) return false;
    { std::istringstream ls(line.substr(13)); ls >> d.remediation; }
    if (!findRemediation(d.remediation)) return false;

    if (!next(line) || line.rfind("Replay       M", 0) != 0) return false;
    {
        std::string body = line.substr(14);
        size_t sp = body.find("  ");
        if (sp == std::string::npos) return false;
        d.replay = std::stoi(body.substr(0, sp));
        if (d.replay < 1 || d.replay > (int)d.moves.size()) return false;
        d.replaynote = body.substr(sp + 2);
    }
    if (next(line)) return false;  // nothing after Replay
    return true;
}

bool validReport(const std::string& text) {
    Drill d;
    if (!parseReport(text, d)) return false;
    return render(d) == text;  // re-render must reproduce the file exactly
}

void save(const std::string& path, const std::string& report) {
    std::ifstream exists(path);
    if (exists.good()) fail("Choose a new file. Existing records are kept.");
    std::ofstream out(path, std::ios::binary);
    if (!out) fail("Could not open the file for writing.");
    out << report;
    out.flush();
    if (!out) fail("Could not save the debrief.");
    std::cerr << "Saved locally  " << path << "\n";
}

std::string load(const std::string& path) {
    std::ifstream in(path, std::ios::binary);
    if (!in) fail("Cannot open the debrief file.");
    std::ostringstream ss; ss << in.rdbuf();
    std::string text = ss.str();
    if (text.empty() || text.size() >= 4096) fail("Expected a short debrief file.");
    for (char c : text) if (c != '\n' && (c < ' ' || c > '~')) fail("Invalid debrief text.");
    if (!validReport(text)) fail("Invalid or incomplete debrief.");
    return text;
}

void infoScenario(const std::string& idRaw) {
    std::string id = idRaw;
    std::transform(id.begin(), id.end(), id.begin(), ::toupper);
    const Scenario* s = findScenario(id);
    if (!s) fail("unknown scenario (try: purple-lab list)");
    std::cerr << "\n  " << s->id << "  " << s->name
              << (s->playable ? "" : "   [EXCLUDED - documented only]") << "\n"
              << "  category   : " << s->cat << " - " << catName(s->cat) << "\n"
              << "  att&ck     : " << s->attck << "\n"
              << "  hypothesis : " << s->hypothesis << "\n";
    if (s->playable)
        std::cerr << "  suggests   : failure=" << s->failmode << "  remediation=" << s->remediation << "\n";
    std::cerr << "\n";
}

}  // namespace

int main(int argc, char** argv) {
    std::string cmd = argc >= 2 ? argv[1] : "list";
    if (cmd == "list") { listCatalogue(); return 0; }
    if (cmd == "info") {
        if (argc < 3) fail("usage: purple-lab info <scenario-id>");
        infoScenario(argv[2]); return 0;
    }
    if (cmd == "new") {
        if (argc < 3) fail("usage: purple-lab new <file>");
        Drill d;
        if (!run(d)) { std::cerr << "Cancelled. No record saved.\n"; return 0; }
        std::string report = render(d);
        save(argv[2], report);
        std::cout << report;
        return 0;
    }
    if (cmd == "open") {
        if (argc < 3) fail("usage: purple-lab open <file>");
        std::cout << load(argv[2]);
        return 0;
    }
    std::cerr << "usage: purple-lab [list | info <id> | new <file> | open <file>]\n";
    return 2;
}
