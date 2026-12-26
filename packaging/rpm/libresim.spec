# The Fedora package: wraps the finished Linux folder of a release, as the AppImage and the Flatpak do. Nothing is compiled.
# Built by tools/package/make_rpm.sh, which gives _version and _folder. The scenery is not in it (the game downloads it into
# the player's own data folder), and the game never writes to /usr: updates come as a new .rpm (core/update/update_install.gd).
Name:           libresim
Version:        %{_version}
Release:        1
Summary:        Flight simulator over the west coast of India and Ladakh
# as a whole, because of the A320 data (docs/LICENSING.md); every part's own licence is in /usr/lib/libresim
License:        GPL-2.0-only
URL:            https://github.com/siddharth2798/libresim
ExclusiveArch:  x86_64

# Godot opens its libraries itself while it runs, so rpm cannot see what it needs: they are listed here by library name, which
# is the same on every distribution that uses rpm. tools/package/try_package.sh in a Fedora container checks the result.
AutoReqProv:    no
Requires:       libc.so.6()(64bit)
Requires:       libfontconfig.so.1()(64bit)
Requires:       libX11.so.6()(64bit)
Requires:       libXcursor.so.1()(64bit)
Requires:       libXext.so.6()(64bit)
Requires:       libXi.so.6()(64bit)
Requires:       libXinerama.so.1()(64bit)
Requires:       libXrandr.so.2()(64bit)
Requires:       libXrender.so.1()(64bit)
Requires:       libxkbcommon.so.0()(64bit)
Requires:       libvulkan.so.1()(64bit)
Requires:       libGL.so.1()(64bit)
Requires:       libasound.so.2()(64bit)
Requires:       libpulse.so.0()(64bit)
Requires:       libudev.so.1()(64bit)
Requires:       libdbus-1.so.3()(64bit)
Requires:       tar
Requires:       gzip
Recommends:     mesa-vulkan-drivers
# the spoken callouts and the radio (core/speech_service.gd)
Recommends:     speech-dispatcher
Recommends:     speech-dispatcher-espeak-ng

# The program is ready made: leave it as Godot wrote it (stripping would break the baked data), and make no debug package.
%global debug_package %{nil}
%global __os_install_post %{nil}
%global _build_id_links none
%global _binary_payload w3.zstdio

%description
A free flight simulator with satellite terrain, real buildings and airports of western India and Ladakh, and three aircraft:
the Cessna 172, the Cessna 208B Grand Caravan EX and the Airbus A320. The scenery is downloaded on the first start.

%install
mkdir -p %{buildroot}/usr/lib/libresim %{buildroot}/usr/bin
cp -R %{_folder}/. %{buildroot}/usr/lib/libresim/
rm %{buildroot}/usr/lib/libresim/libresim.desktop %{buildroot}/usr/lib/libresim/libresim.png
ln -s ../lib/libresim/libresim.sh %{buildroot}/usr/bin/libresim
install -d %{buildroot}/usr/share/applications %{buildroot}/usr/share/icons/hicolor/512x512/apps %{buildroot}/usr/share/metainfo
# org.freesim.FreeSim and not libresim: launch.sh writes a libresim.desktop into the home folder, which would hide this one
sed -e 's/^Exec=.*/Exec=libresim/' -e 's/^Icon=.*/Icon=org.freesim.FreeSim/' %{_folder}/libresim.desktop > %{buildroot}/usr/share/applications/org.freesim.FreeSim.desktop
install -m 644 %{_folder}/libresim.png %{buildroot}/usr/share/icons/hicolor/512x512/apps/org.freesim.FreeSim.png
install -m 644 %{_metainfo} %{buildroot}/usr/share/metainfo/org.freesim.FreeSim.metainfo.xml
find %{buildroot}/usr -type d -exec chmod 755 {} +
find %{buildroot}/usr/lib/libresim -type f -exec chmod 644 {} +
chmod 755 %{buildroot}/usr/lib/libresim/libresim.x86_64 %{buildroot}/usr/lib/libresim/libresim.sh

%files
%defattr(-,root,root,-)
/usr/lib/libresim
/usr/bin/libresim
/usr/share/applications/org.freesim.FreeSim.desktop
/usr/share/icons/hicolor/512x512/apps/org.freesim.FreeSim.png
/usr/share/metainfo/org.freesim.FreeSim.metainfo.xml
