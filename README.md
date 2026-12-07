# mTOKENS

## About

mTOKENS is a macOS menu bar app that shows how much of your AI quotas and credits is left. It reads Claude Code's usage windows and the ElevenLabs balance, reads other balances (Google AI credits, HeyGen, Higgsfield, Un.tablo, Jev) from their web pages through wCLAUDE, and warns you when you spend faster than a window refills. Part of the DESKTOP MAC TOOLKIT. Inspired by [Tokens on Track](https://github.com/gnibu/tokens-on-track).

Requires macOS 14 or later. Interface in French, English, Spanish and Italian.

## En français

mTOKENS montre dans la barre de menus ce qu'il reste de tes quotas et crédits d'IA : fenêtres de Claude Code, solde ElevenLabs, crédits Google IA, HeyGen, Higgsfield, Un.tablo et Jev lus automatiquement dans wCLAUDE, avec les comptes qui y sont connectés. Une carte de bureau est disponible. L'appli prévient quand tu dépenses plus vite que la fenêtre ne se recharge.

Les jetons existants sont lus dans le Trousseau, sans être renouvelés ni copiés. Quand celui de Claude Code expire, lance `claude` dans un terminal. Le quota Antigravity n'apparaît que si sa connexion est lisible.

## Build

```bash
./build_app.sh
```

`DEV=1` builds `mTOKENS Dev.app` without installing it.

## Support / Soutenir

♥ [GitHub Sponsors](https://github.com/sponsors/starbudweiser)
