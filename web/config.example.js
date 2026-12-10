// Copy to web/config.local.js (git-ignored) and fill in your own values.
// MAP_PROVIDER: "leaflet" = free OpenStreetMap basemap, no key needed;
//               "google"  = Google Maps (needs MAPS_API_KEY, restricted by HTTP referrer
//                           to http://127.0.0.1:8000/* and to the Maps JavaScript API).
// Leave MAP_PROVIDER empty to use Google when a key is set, otherwise Leaflet.
window.WOGM_CONFIG = { MAP_PROVIDER: "", MAPS_API_KEY: "", MAP_ID: "" };
