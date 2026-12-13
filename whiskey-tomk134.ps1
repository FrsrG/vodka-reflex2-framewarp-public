# The author's whole Whiskey setup in one line (see -Preset tomk134 in install.ps1):
#     irm https://raw.githubusercontent.com/tomk134/vodka-reflex2-framewarp-public/main/whiskey-tomk134.ps1 | iex
& ([scriptblock]::Create((Invoke-RestMethod 'https://raw.githubusercontent.com/tomk134/vodka-reflex2-framewarp-public/main/install.ps1'))) -Target whiskey -Preset tomk134
