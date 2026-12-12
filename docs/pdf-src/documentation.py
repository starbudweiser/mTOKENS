"""mTOKENS, documentation (FR | EN)."""
from socle_pdf import *

d = Doc("documentation", ("Documentation", "Documentation"), "cover-documentation.jpg")
d.cover(("Installer l'appli, lire ses compteurs et régler les alertes.", "Install the app, read its meters and set up alerts."))
d.toc()

S = ("Démarrer", "Start")
d.opener("1", ("Prise en main", "Getting started"),
         ("Tes quotas et crédits d'IA dans la barre de menus.", "Your AI quotas and credits in the menu bar."), "start.jpg", S)
d.add(title(("Installer", "Install"), ("Ce qu'il faut", "What you need")) +
      steps([("Télécharge mTOKENS.zip depuis la dernière version sur GitHub, puis glisse l'appli dans Applications. Il faut macOS 14 ou plus récent.",
              "Download mTOKENS.zip from the latest GitHub release and drag the app to Applications. macOS 14 or later is required."),
             ("Pour Claude, connecte-toi une fois avec la commande claude de Claude Code.",
              "For Claude, sign in once with Claude Code's claude command."),
             ("Pour ElevenLabs, saisis ta clé API dans Réglages, page Crédits.",
              "For ElevenLabs, enter your API key in Settings, Credits page."),
             ("Pour les autres soldes, ouvre Réglages, Crédits et clique « Se connecter » : tu t'identifies une fois dans la fenêtre de mTOKENS, ou dans wCLAUDE si tu l'as.",
              "For the other balances, open Settings, Credits and click “Sign in”: you sign in once in the mTOKENS window, or in wCLAUDE if you have it.")]), S)
d.add(title(("Panneau", "Panel"), ("Lire le panneau", "Reading the panel")) +
      shot_side("panel", "Un clic sur l'icône ouvre le panneau. Chaque barre montre la part consommée d'une fenêtre. Le trait indique où tu en serais en dépensant à rythme régulier. Vert jusqu'à la cible, orange jusqu'à une fois et demie, rouge au-delà ou au-dessus de 90 %. Pour un crédit, la barre montre ce qui reste, quand la plateforme donne un total.",
                "Click the icon to open the panel. Each bar shows how much of a window is used. The tick marks where you would be if you spent evenly. Green up to the target, orange up to one and a half times, red beyond that or above 90%. For a credit, the bar shows what is left, when the platform gives a total.", width="70mm"), S)

C = ("Soldes", "Balances")
d.opener("2", ("Crédits et carte", "Credits and card"),
         ("D'où viennent les chiffres.", "Where the numbers come from."), "credits.jpg", C, right=True)
d.add(title(("Sources", "Sources"), ("Les plateformes suivies", "Tracked platforms")) +
      table((["Plateforme", "Source"], ["Platform", "Source"]),
            [(["Claude", "Connexion de Claude Code"], ["Claude", "Claude Code sign-in"]),
             (["ElevenLabs", "Clé API"], ["ElevenLabs", "API key"]),
             (["Google IA", "Page Google One"], ["Google AI", "Google One page"]),
             (["HeyGen, Higgsfield", "Page d'utilisation"], ["HeyGen, Higgsfield", "Usage page"]),
             (["Un.tablo, Jev", "Page des crédits"], ["Un.tablo, Jev", "Credits page"])]) +
      note(("Les soldes web sont relus toutes les heures. mTOKENS ouvre la page, lit son texte et la referme, dans wCLAUDE ou dans sa propre fenêtre. Il ne voit ni mot de passe ni cookie. Si une page change de présentation, la lecture peut cesser jusqu'à une mise à jour.",
            "Web balances are read every hour. mTOKENS opens the page, reads its text and closes it, in wCLAUDE or in its own window. It sees no password or cookie. If a page changes its layout, reading may stop until an update.")), C)
d.add(title(("Réglages", "Settings"), ("La page Crédits", "The Credits page")) +
      shot("credits", ("« Se connecter » ouvre la page du service.", "“Sign in” opens the service's page."), width="105mm"), C)
d.add(title(("Bureau", "Desktop"), ("La carte flottante", "The floating card")) +
      shot_side("card", "La carte reprend la fenêtre la plus chargée et une ligne par compteur. Active-la dans Réglages, page Général. Elle reste derrière les fenêtres, ou devant si tu le demandes. Déplace-la où tu veux, sa place est retenue.",
                "The card shows the most loaded window and one line per meter. Turn it on in Settings, General page. It stays behind your windows, or in front if you ask. Drag it anywhere; its position is remembered.", width="70mm"), C)

R = ("Réglages", "Settings")
d.chapter("3", ("Alertes et confort", "Alerts and comfort"))
d.add(title(("Alertes", "Alerts"), ("Être prévenu", "Getting warned")) +
      bullets([("Alerte quand une fenêtre dépasse le pourcentage choisi.", "Warning when a window passes the percentage you chose."),
               ("Alerte quand tu dépenses à plus d'une fois et demie la cible, puis à plus de trois fois.", "Warning when you spend above one and a half times the target, then above three times."),
               ("Alerte de solde bas.", "Low balance warning."),
               ("Les heures de travail répartissent le quota sur les jours et les heures choisis.", "Working hours spread the quota over the days and hours you choose.")]), R)
d.add(title(("Apparence", "Appearance"), ("Lisibilité", "Readability")) +
      shot("look", ("Thème, police très lisible, taille du texte et de l'interface (⌥ +, ⌥ −, ⌥ 0).", "Theme, highly readable font, text and interface size (⌥ +, ⌥ −, ⌥ 0)."), width="105mm"), R)
d.add(title(("Licence", "License"), ("Libre et gratuit", "Free and open source")) +
      identity("mTOKENS fait partie du DESKTOP MAC TOOLKIT. Idée reprise de Tokens on Track, de gnibu. Sans lien avec les services cités.",
               "mTOKENS is part of the DESKTOP MAC TOOLKIT. The idea comes from gnibu's Tokens on Track. Not affiliated with the services named."), R)
