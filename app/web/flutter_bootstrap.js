{{flutter_js}}
{{flutter_build_config}}

// No serviceWorkerSettings: the app ships its own network-first sw.js
// (registered in index.html). Flutter's deprecated worker shares the same
// scope and would replace ours, then unregister itself and reload the page.
_flutter.loader.load();
