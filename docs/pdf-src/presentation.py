"""mTOKENS, document « Présentation » (FR | EN)."""
from socle_pdf import *

d = Doc("presentation", ("Présentation", "Overview"), "cover-presentation.jpg")
d.cover(("Ce qu'il reste de tes quotas et crédits d'IA, dans la barre de menus du Mac.",
         "What is left of your AI quotas and credits, in the Mac menu bar."))
d.toc(art="toc-presentation.jpg")

W = ("Présentation", "Overview")
d.opener("1", ("Pourquoi mTOKENS", "Why mTOKENS"),
         ("Chaque service d'IA a son compteur, sur sa propre page. Un quota vide se découvre souvent en plein travail.",
          "Each AI service has its own meter, on its own page. You often find out a quota is empty in the middle of a task."),
         "why.jpg", W)
d.add(title(("Présentation", "Overview"), ("Ce que suit mTOKENS", "What mTOKENS tracks")) +
      cards([("Fenêtres de Claude", "La part consommée sur 5 heures et sur la semaine, avec l'heure de remise à zéro. Le quota d'Antigravity s'ajoute quand sa connexion est lisible.",
              "Claude windows", "How much of the 5-hour and weekly windows is used, with the reset time. The Antigravity quota appears too when its sign-in is readable."),
             ("Crédits", "ElevenLabs, Google IA, HeyGen, Higgsfield, Un.tablo et Jev, rassemblés dans une seule liste.",
              "Credits", "ElevenLabs, Google AI, HeyGen, Higgsfield, Un.tablo and Jev, gathered in one list."),
             ("Rythme de dépense", "Un repère sur chaque fenêtre montre où tu en serais en dépensant de façon régulière. La couleur passe à l'orange puis au rouge quand tu vas trop vite.",
              "Spending pace", "A tick on each window shows where you would be if you spent evenly. The colour turns orange, then red, when you go too fast."),
             ("Alertes", "Une notification quand une fenêtre approche de sa limite ou qu'un solde devient bas.",
              "Alerts", "A notification when a window nears its limit or a balance runs low.")]), W)
# Sans « display: block », le fond noir du cadre dépasse sous les captures.
d.add("<style>.shot img { display: block }</style>" +
      title(("Panneau", "Panel"), ("Tout sur une vue", "Everything in one view")) +
      shot_side("panel", "Un clic sur l'icône ouvre le panneau. La phrase du haut désigne la fenêtre la plus en difficulté. Dessous, une ligne par compteur avec sa barre, sa valeur et l'heure de remise à zéro ou de lecture. Les captures montrent des valeurs d'exemple.",
                "Click the icon to open the panel. The sentence at the top names the window in the worst shape. Below it, one line per meter with its bar, its value and the reset or reading time. The screenshots show sample values.", width="70mm"), W)

H = ("Fonctionnement", "How it works")
d.opener("2", ("Comment ça marche", "How it works"),
         ("L'appli réutilise les connexions déjà présentes sur ton Mac et lit les pages des services que tu utilises.",
          "The app reuses the sign-ins already on your Mac and reads the pages of the services you use."),
         "how.jpg", H, right=True)
d.add(title(("Fonctionnement", "How it works"), ("En trois étapes", "In three steps")) +
      steps([("<b>Installer.</b> Glisse mTOKENS dans Applications et ouvre-le. L'icône apparaît dans la barre de menus.",
              "<b>Install.</b> Drag mTOKENS to Applications and open it. The icon appears in the menu bar."),
             ("<b>Brancher les comptes.</b> Claude Code connecté suffit pour Claude. ElevenLabs demande une clé API. Pour les autres, tu te connectes une fois sur leur site.",
              "<b>Connect your accounts.</b> A signed-in Claude Code is enough for Claude. ElevenLabs needs an API key. For the others, you sign in once on their site."),
             ("<b>Laisser faire.</b> Les quotas sont relus toutes les 10 minutes, réglable de 5 à 60. Les soldes web le sont toutes les heures.",
              "<b>Let it run.</b> Quotas are read every 10 minutes, adjustable from 5 to 60. Web balances are read every hour.")]) +
      note(("Si <b>wCLAUDE</b> est installé, les pages sont lues avec ses comptes déjà ouverts. Sans lui, mTOKENS utilise sa propre fenêtre de connexion.",
            "If <b>wCLAUDE</b> is installed, pages are read with the accounts already open there. Without it, mTOKENS uses its own sign-in window.")), H)
d.add(title(("Réglages", "Settings"), ("La page Crédits", "The Credits page")) +
      shot("credits", ("Une ligne par plateforme, avec sa source, son solde et un bouton pour ouvrir sa page ou changer la clé.",
                       "One line per platform, with its source, its balance and a button to open its page or change the key."), width="108mm"), H)
d.add(title(("Bureau", "Desktop"), ("La carte de bureau", "The desktop card")) +
      shot_side("card", "En option, une carte reste sur le bureau avec la fenêtre la plus chargée et les compteurs qui ont une barre. L'icône de la barre de menus se réduit alors à un anneau.",
                "An optional card stays on the desktop with the most loaded window and the meters that have a bar. The menu bar icon then shrinks to a single ring.", width="70mm"), H)

B = ("En bref", "At a glance")
d.opener("3", ("En bref", "At a glance"),
         ("La fiche technique et les limites de mTOKENS.", "The specs and limits of mTOKENS."),
         "brief.jpg", B)
d.add(title(("En bref", "At a glance"), ("Fiche technique", "Facts and limits")) +
      table((["Sujet", "Détail"], ["Topic", "Detail"]),
            [(["Version", "1.0.5, licence MIT"], ["Version", "1.0.5, MIT license"]),
             (["Système", "macOS 14 ou plus, Apple Silicon"], ["System", "macOS 14 or later, Apple Silicon"]),
             (["Langues", "français, anglais, espagnol, italien"], ["Languages", "French, English, Spanish, Italian"]),
             (["Apparence", "sombre, clair ou automatique"], ["Appearance", "dark, light or automatic"])]) +
      h3(("Les limites", "Limits")) +
      bullets([("Si un service change la présentation de sa page, la lecture de son solde peut cesser jusqu'à une mise à jour.",
                "If a service changes the layout of its page, reading its balance may stop until an update."),
               ("Le quota d'Antigravity passe par un accès non documenté et disparaît quand sa connexion n'est plus lisible.",
                "The Antigravity quota uses an undocumented endpoint and disappears when its sign-in can no longer be read."),
               ("Les jetons de Claude Code et d'Antigravity sont lus dans le Trousseau, sans être renouvelés ni copiés.",
                "Claude Code and Antigravity tokens are read from the Keychain. They are never renewed or copied.")]), B)

L_ = ("Licence", "License")
d.chapter("4", ("Licence et soutien", "License and support"))
d.add(title(("Licence et soutien", "License and support"), ("Libre et gratuit", "Free and open source")) +
      identity("mTOKENS fait partie du DESKTOP MAC TOOLKIT.", "mTOKENS is part of the DESKTOP MAC TOOLKIT.") +
      text(["Publié sous <b>licence MIT</b>, sans garantie. Le code est sur <b>github.com/starbudweiser/mTOKENS</b>. L'idée vient de Tokens on Track, de gnibu. Sans lien avec les services cités."],
           ["Released under the <b>MIT license</b>, without warranty. The code is at <b>github.com/starbudweiser/mTOKENS</b>. The idea comes from gnibu's Tokens on Track. Not affiliated with the services named."], tags=True) +
      note(("<b>♥ Soutenir le projet</b> : facultatif, aucune fonction n'est bloquée. github.com/sponsors/starbudweiser",
            "<b>♥ Support the project</b>: optional, no feature is locked. github.com/sponsors/starbudweiser")), L_)
