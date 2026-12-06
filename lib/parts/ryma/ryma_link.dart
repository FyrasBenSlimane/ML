import 'ryma_link_stub.dart' if (dart.library.js_interop) 'ryma_link_web.dart' as impl;

/// RYMA'S PART — opens an outside page (a map search) in a new tab. Web only for now; returns false elsewhere
/// so the page can say so. TODO(integration): on mobile, use the team's Mapbox map + geolocator instead.
bool openLink(String url) => impl.open(url);
