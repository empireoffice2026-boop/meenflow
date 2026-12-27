{{flutter_js}}
{{flutter_build_config}}

// No serviceWorkerSettings: index.html unregisters service workers, and
// registering one here made every visit wait 4 seconds before starting.
_flutter.loader.load();
