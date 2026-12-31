Name:           post-apollo-storage-reclaim
Version:        1.0.0
Release:        1%{?dist}
Summary:        Post Apollo one-shot empty Btrfs data-group reclaim helper
License:        PolyForm-Noncommercial-1.0.0
URL:            https://github.com/kudokudo1/The-Post-Apollo-Project
BuildArch:      noarch
Source0:        post-apollo-btrfs-reclaim
Source1:        org.postapollo.storage.reclaim.policy
Source2:        LICENSE.md
Requires:       python3
Requires:       polkit
# Keep the reviewed isolated-interpreter shebang byte-exact.
%global __brp_mangle_shebangs_exclude_from ^/usr/libexec/post-apollo-btrfs-reclaim$
%global debug_package %{nil}

%description
The fixed, installed root-owned capability used by CPU++ Storage CAP.
Only one explicitly authorized empty-data-group Btrfs reclaim is admitted;
the package installs no daemon, timer, automatic balance, or reusable grant.

%prep

%build

%install
install -D -m 0755 %{SOURCE0} %{buildroot}%{_libexecdir}/post-apollo-btrfs-reclaim
install -D -m 0644 %{SOURCE1} %{buildroot}%{_datadir}/polkit-1/actions/org.postapollo.storage.reclaim.policy
install -D -m 0644 %{SOURCE2} %{buildroot}%{_licensedir}/%{name}/LICENSE.md

%files
%attr(0755,root,root) %{_libexecdir}/post-apollo-btrfs-reclaim
%attr(0644,root,root) %{_datadir}/polkit-1/actions/org.postapollo.storage.reclaim.policy
%license %attr(0644,root,root) %{_licensedir}/%{name}/LICENSE.md
