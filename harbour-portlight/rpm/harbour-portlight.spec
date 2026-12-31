Name:       harbour-portlight

Summary:    Portlight
Version:    0.1.0
Release:    4
License:    MIT
URL:        http://example.org/
Source0:    %{name}-%{version}.tar.bz2
Requires:   sailfishsilica-qt5 >= 0.10.9
Requires:   libsailfishapp-launcher
Requires:   nemo-qml-plugin-configuration-qt5
Requires:   nemo-qml-plugin-dbus-qt5
Requires:   qt5-qtsvg-plugin-imageformat-svg
BuildRequires:  pkgconfig(sailfishapp) >= 1.0.3
BuildRequires:  pkgconfig(Qt5Core)
BuildRequires:  pkgconfig(Qt5Qml)
BuildRequires:  pkgconfig(Qt5Quick)
BuildRequires:  pkgconfig(Qt5Concurrent)
BuildRequires:  desktop-file-utils
BuildRequires:  pkgconfig(qt5embedwidget)

%description
Don't know yet


%prep
%setup -q -n %{name}-%{version}

%build

%qmake5 harbour-portlight.pro

%make_build


%install
%qmake5_install

%{__strip} --strip-unneeded %{buildroot}%{_bindir}/%{name}
desktop-file-install --delete-original         --dir %{buildroot}%{_datadir}/applications                %{buildroot}%{_datadir}/applications/*.desktop
find %{buildroot}%{_datadir}/%{name}/qml %{buildroot}%{_datadir}/%{name}/licenses -type f -exec chmod 0644 {} +
sed -i 's/\r$//' %{buildroot}%{_datadir}/%{name}/licenses/md4c/LICENSE.md

%files
%defattr(-,root,root,-)
%dir %{_datadir}/%{name}
%{_datadir}/%{name}/qml
%{_datadir}/%{name}/translations
%dir %{_datadir}/%{name}/licenses
%dir %{_datadir}/%{name}/licenses/md4c
%{_bindir}/%{name}
%{_datadir}/applications/%{name}.desktop
%{_datadir}/icons/hicolor/*/apps/%{name}.png
%license %{_datadir}/%{name}/licenses/THIRD-PARTY-NOTICES.md
%license %{_datadir}/%{name}/licenses/LICENSE
%license %{_datadir}/%{name}/licenses/md4c/LICENSE.md

%changelog
* Wed Dec 30 2026 Portlight contributors - %{version}-%{release}
- Package Portlight and its third-party notices.
