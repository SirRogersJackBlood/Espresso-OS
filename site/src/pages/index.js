import clsx from 'clsx';
import Link from '@docusaurus/Link';
import useDocusaurusContext from '@docusaurus/useDocusaurusContext';
import Layout from '@theme/Layout';
import styles from './index.module.css';

const CUP = String.raw`
            ( (
             ) )
          ........
       .-"        "-.
      :   C A F É    :_
      :    O S       : )
       '._        _.'_/
          '------'
       ~ tiny Linux, big flavor ~
`;

const BEANS = String.raw`
   .-.     .-.     .-.
  (   )   (   )   (   )
   '-'     '-'     '-'
  roast · grind · brew
`;

function AsciiArt({art, className}) {
  return <pre className={clsx(styles.ascii, className)}>{art}</pre>;
}

function Hero() {
  const {siteConfig} = useDocusaurusContext();
  return (
    <header className={clsx('hero', styles.hero)}>
      <div className="container">
        <AsciiArt art={CUP} className={styles.cup} />
        <h1 className={styles.title}>{siteConfig.title}</h1>
        <p className={styles.tagline}>{siteConfig.tagline}</p>
        <div className={styles.buttons}>
          <Link className="button button--primary button--lg" to="/docs/intro">
            Read the Docs →
          </Link>
          <Link
            className="button button--secondary button--lg"
            to="/docs/getting-started/download">
            Download &amp; Boot
          </Link>
        </div>
        <AsciiArt art={BEANS} className={styles.beans} />
      </div>
    </header>
  );
}

const CARDS = [
  {t: 'Tiny', d: 'A few megabytes. Boots from RAM on the oldest x86-64 machines, BIOS first.'},
  {t: 'One ISO', d: 'A single hybrid image boots both BIOS and UEFI — no separate builds.'},
  {t: 'RedSquash', d: 'Erasure-coded driver packs: lose any 2 of 6 shares, still rebuilds.'},
  {t: 'Three editions', d: 'Core shell, Espresso OS pentest kit, and a slim Hyprland GUI.'},
];

export default function Home() {
  const {siteConfig} = useDocusaurusContext();
  return (
    <Layout title={siteConfig.title} description={siteConfig.tagline}>
      <Hero />
      <main className="container margin-vert--xl">
        <div className="row">
          {CARDS.map((c) => (
            <div key={c.t} className="col col--3">
              <div className={styles.card}>
                <h3>{c.t}</h3>
                <p>{c.d}</p>
              </div>
            </div>
          ))}
        </div>
      </main>
    </Layout>
  );
}
