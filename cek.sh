O=$1; UA="Jagaku/1.0 (personal weather map; github.com/keyoniam237-source/jaga-pengingat)"; g() { curl -sS -m 60 -A "$UA" -w "  [%{http_code} %{size_download}B %{time_total}s]\n" "$@"; }
date -u
echo "== METAR"; g "https://aviationweather.gov/api/data/metar?bbox=-8.3,110.0,-6.8,111.7&format=json&hours=3" | head -c 6000
g "https://aviationweather.gov/api/data/metar?ids=WAHQ,WARQ,WAHI,WAHS,WARS&format=raw&hours=6" | head -40
echo "== BMKG"; g "https://www.bmkg.go.id/publik/cuaca/33.72.01.1001" -o $O/bmkg.json; head -c 1500 $O/bmkg.json; echo; g "https://api.bmkg.go.id/publik/prakiraan-cuaca?adm4=33.72.01.1001" -o $O/bmkg2.json; head -c 1200 $O/bmkg2.json; echo
echo "== RainViewer"; g "https://api.rainviewer.com/public/weather-maps.json" -o $O/rv.json; head -c 900 $O/rv.json; echo
P=$(python3 -c "import json;d=json.load(open('$O/rv.json'));print(d['host']+d['radar']['past'][-1]['path'])"); for z in "5/25/16" "6/51/33" "7/103/66"; do n=${z//\//-}; g "$P/512/$z/2/1_1.png" -o $O/radar-$n.png; g "https://tilecache.rainviewer.com/v2/coverage/0/512/$z/0/0_0.png" -o $O/cover-$n.png; done
echo "== GIBS"; for m in 30 60 90 120; do T=$(date -u -d "-$m min" +%Y-%m-%dT%H:%M:00Z); T=$(python3 -c "t='$T';print(t[:15]+'0:00Z')"); for L in Himawari_AHI_Band13_Clean_Infrared Himawari_AHI_Air_Mass; do g "https://gibs.earthdata.nasa.gov/wms/epsg4326/best/wms.cgi?SERVICE=WMS&VERSION=1.3.0&REQUEST=GetMap&LAYERS=$L&CRS=EPSG:4326&BBOX=-13,103,-2,118&WIDTH=900&HEIGHT=660&FORMAT=image/png&TIME=$T" -o $O/gibs-$m-$L.png; file $O/gibs-$m-$L.png; done; done
echo "== Open-Meteo"; g "https://api.open-meteo.com/v1/forecast?latitude=-7.5755&longitude=110.8243&current=temperature_2m,precipitation,cloud_cover,wind_speed_10m,wind_direction_10m,weather_code"
echo "== Overpass"; cat > /tmp/q <<'Q'
[out:json][timeout:170][bbox:-7.665,110.734,-7.486,110.914];
(way[highway~"^(motorway|trunk|primary|secondary|tertiary|motorway_link|trunk_link|primary_link|secondary_link|unclassified|residential|living_street)$"];way[railway=rail];way[waterway~"^(river|canal|stream)$"];way[natural=water];relation[natural=water];way[leisure~"^(park|stadium)$"];way[aeroway=runway];);out tags geom qt;
(node[place~"^(city|town|suburb|village|quarter)$"];nwr[railway=station];nwr[aeroway=aerodrome];nwr[tourism~"^(attraction|museum)$"][wikidata];nwr[leisure=stadium][name];nwr[amenity=university][name];nwr[historic][wikidata];);out tags center qt;
relation[boundary=administrative][admin_level=5](-7.58,110.82,-7.57,110.83);out tags geom;
Q
for H in https://overpass-api.de/api/interpreter https://overpass.private.coffee/api/interpreter https://overpass.kumi.systems/api/interpreter; do g --max-time 180 --data-urlencode data@/tmp/q $H -o /tmp/solo.json; head -c 200 /tmp/solo.json; if python3 -c "import json;assert len(json.load(open('/tmp/solo.json'))['elements'])>1000"; then gzip -9c /tmp/solo.json > $O/solo.json.gz; ls -l $O/solo.json.gz; break; fi; done
