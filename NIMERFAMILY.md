# NimerFamily preview

An independent GPL-3.0 Android TV launcher derived from LTvLauncher/FLauncher. The master branch and upstream launcher remain unchanged.

- Default Midnight gradient, rounded premium app tiles, smooth focus animation and NimerFamily header.
- Sports button: NFL, NBA, MLB and NHL scoreboard with refresh every 60 seconds while open; uses an unofficial ESPN endpoint that may be delayed or unavailable. Opening this panel makes HTTPS requests to ESPN.
- Gamepad button: choose the HDMI input connected to Xbox. The last successfully switched port is remembered and shown first. TV firmware must support input switching.
- Continue Watching is enabled by default and requires compatible Android Watch Next providers. Weather requires configured upstream weather integration (such as Breezy Weather). Custom wallpapers and clock remain available.

## Preview build
The NimerFamily preview APK workflow produces an ARM32/ARM64 universal APK and SHA256 checksum. Download its ZIP artifact from Actions, extract it, and install the APK using ADBox. The package is `com.nimerfamily.tv`, separate from LTvLauncher and Projectivy. Each preview build uses a fresh temporary signing key; uninstall the previous NimerFamily preview before installing another, which clears its settings. A persistent signing key is needed for seamless updates.

Test app launches, D-pad navigation, HDMI switching, settings, and home-button behavior before enabling the Home Button Fix. Disable Projectivy's override before enabling another launcher override; keep Google TV installed. If a problem occurs, return to the original launcher via TV settings. No system package changes are required to test this preview.
