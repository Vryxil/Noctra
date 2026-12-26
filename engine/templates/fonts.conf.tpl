<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
<!-- Generado por NOCTRA. Solo lo usa Dolphin cuando se abre desde la shell. -->
<fontconfig>
  <include ignore_missing="yes">/etc/fonts/fonts.conf</include>
  <match target="pattern"><test name="family"><string>sans-serif</string></test><edit name="family" mode="prepend" binding="strong"><string>{{fontText}}</string></edit></match>
  <match target="pattern"><test name="family"><string>Sans Serif</string></test><edit name="family" mode="prepend" binding="strong"><string>{{fontText}}</string></edit></match>
  <match target="pattern"><test name="family"><string>monospace</string></test><edit name="family" mode="prepend" binding="strong"><string>{{fontMono}}</string></edit></match>
</fontconfig>
