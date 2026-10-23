// @ts-check
import {themes as prismThemes} from 'prism-react-renderer';

// Café OS "espresso" syntax theme — warm browns/amber instead of lime+purple.
const coffeeTheme = {
  plain: {color: '#e8dcc9', backgroundColor: '#33271c'},
  styles: [
    {types: ['comment', 'prolog', 'cdata'], style: {color: '#8a7559', fontStyle: 'italic'}},
    {types: ['punctuation'], style: {color: '#c9b79c'}},
    {types: ['keyword', 'operator', 'tag'], style: {color: '#e0a157'}},
    {types: ['function', 'function-name'], style: {color: '#f2cfa3'}},
    {types: ['string', 'char', 'attr-value', 'inserted'], style: {color: '#c2a878'}},
    {types: ['number', 'boolean', 'constant', 'symbol'], style: {color: '#d9904a'}},
    {types: ['class-name', 'builtin', 'attr-name'], style: {color: '#e7b06e'}},
    {types: ['variable', 'property'], style: {color: '#e8dcc9'}},
    {types: ['deleted'], style: {color: '#c76b5a'}},
  ],
};

/** @type {import('@docusaurus/types').Config} */
const config = {
  title: 'Café OS',
  tagline: 'A tiny, backwards-compatible Linux you can carry on a coffee break',
  favicon: 'img/favicon.ico',

  future: {
    v4: true,
  },

  url: 'https://cafeos.example.com',
  baseUrl: '/',

  organizationName: 'cafeos',
  projectName: 'cafeos',

  onBrokenLinks: 'warn',

  i18n: {
    defaultLocale: 'en',
    locales: ['en'],
  },

  presets: [
    [
      'classic',
      /** @type {import('@docusaurus/preset-classic').Options} */
      ({
        docs: {
          sidebarPath: './sidebars.js',
          routeBasePath: 'docs',
          editUrl: undefined,
        },
        blog: false,
        theme: {
          customCss: './src/css/custom.css',
        },
      }),
    ],
  ],

  themeConfig:
    /** @type {import('@docusaurus/preset-classic').ThemeConfig} */
    ({
      image: 'img/docusaurus-social-card.jpg',
      colorMode: {
        defaultMode: 'dark',
        respectPrefersColorScheme: false,
      },
      navbar: {
        title: 'Café OS',
        items: [
          {
            type: 'docSidebar',
            sidebarId: 'docsSidebar',
            position: 'left',
            label: 'Docs',
          },
          {
            href: 'https://github.com/Mik3XC',
            label: 'GitHub',
            position: 'right',
          },
        ],
      },
      footer: {
        style: 'dark',
        links: [
          {
            title: 'Docs',
            items: [
              {label: 'Introduction', to: '/docs/intro'},
              {label: 'Getting Started', to: '/docs/getting-started/download'},
              {label: 'Command Cheat Sheet', to: '/docs/reference/commands'},
            ],
          },
          {
            title: 'Editions',
            items: [
              {label: 'Core', to: '/docs/editions/core'},
              {label: 'Espresso OS (Pentest)', to: '/docs/editions/espresso'},
              {label: 'GUI', to: '/docs/editions/gui'},
            ],
          },
          {
            title: 'More',
            items: [
              {label: 'Roadmap', to: '/docs/project/roadmap'},
              {label: 'GitHub', href: 'https://github.com/Mik3XC'},
            ],
          },
        ],
        copyright: `Café OS — brewed ${new Date().getFullYear()}. Built with Docusaurus.`,
      },
      prism: {
        theme: coffeeTheme,
        darkTheme: coffeeTheme,
        additionalLanguages: ['bash'],
      },
    }),
};

export default config;
