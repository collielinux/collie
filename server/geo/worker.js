// geo.embie.tech: tells a Collie machine roughly where its network is, for the
// weather panel and the timezone the setup form offers first. Cloudflare
// already knows this about every request; nothing is stored or passed on.
export default {
  fetch(request) {
    const { city, region, country, latitude, longitude, timezone } = request.cf ?? {};
    const place = {
      name: city ?? region ?? country,
      latitude: latitude === undefined ? undefined : Number(latitude),
      longitude: longitude === undefined ? undefined : Number(longitude),
      timezone,
    };
    return Response.json(place, { headers: { "cache-control": "no-store" } });
  },
};
