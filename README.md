# mTOKENS

## About

mTOKENS is a macOS menu bar app that shows how much of your AI quotas and credits is left. It reads Claude Code's usage windows and the ElevenLabs balance, reads other balances from their web pages or lets you type them in, and warns you when you spend faster than a window refills. Part of the DESKTOP MAC TOOLKIT. Inspired by [Tokens on Track](https://github.com/gnibu/tokens-on-track).

Requires macOS 14 or later. Interface in French, English, Spanish and Italian.

## En français

mTOKENS montre dans la barre de menus ce qu'il reste de tes quotas et crédits d'IA : fenêtres de Claude Code, solde ElevenLabs, soldes lus sur les pages web des autres plateformes ou saisis à la main. Une carte de bureau est disponible. L'appli prévient quand tu dépenses plus vite que la fenêtre ne se recharge.

Les jetons existants sont lus dans le Trousseau, sans être renouvelés ni copiés. Quand celui de Claude Code expire, lance `claude` dans un terminal. Le quota Antigravity se saisit à la main si sa connexion n'est pas lisible.

## Build

```bash
./build_app.sh
```

`DEV=1` builds `mTOKENS Dev.app` without installing it.

## Support / Soutenir

♥ [GitHub Sponsors](https://github.com/sponsors/starbudweiser)
