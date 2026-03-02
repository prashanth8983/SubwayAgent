/// Curated NYC subway station data for the N, Q, R, W network
/// (+ key transfer stations on connecting lines).
///
/// Stop IDs match MTA GTFS static stops.txt (parent station format).
/// Directional platform IDs are parentId + 'N' or 'S'.
/// sortIndex: south = low, north = high — used to determine travel direction.
class SubwayStation {
  final String id;            // Parent stop ID, e.g. 'R42'
  final String name;          // Display name, e.g. 'Bay Ridge Av'
  final String northboundId;  // GTFS-RT stop ID for northbound platform, e.g. 'R42N'
  final String southboundId;  // GTFS-RT stop ID for southbound platform, e.g. 'R42S'
  final double lat;
  final double lng;
  final List<String> lines;   // Subway lines serving this station
  final int sortIndex;        // Used for north/south direction detection

  const SubwayStation({
    required this.id,
    required this.name,
    required this.northboundId,
    required this.southboundId,
    required this.lat,
    required this.lng,
    required this.lines,
    required this.sortIndex,
  });

  @override
  String toString() => name;
}

/// All stations in the curated NQRW network + key transfers.
/// Sorted by sortIndex (south to north) for readability — the list order
/// does NOT matter; direction is always determined by sortIndex comparison.
const List<SubwayStation> kAllStations = [
  // ── N/Q Coney Island branch (southernmost) ───────────────────────────────
  SubwayStation(
    id: 'Q05', name: 'Coney Island-Stillwell Av',
    northboundId: 'Q05N', southboundId: 'Q05S',
    lat: 40.577422, lng: -73.981233,
    lines: ['D', 'F', 'N', 'Q'], sortIndex: 1,
  ),
  SubwayStation(
    id: 'Q04', name: 'Neptune Av',
    northboundId: 'Q04N', southboundId: 'Q04S',
    lat: 40.581011, lng: -73.974661,
    lines: ['N', 'Q'], sortIndex: 2,
  ),
  SubwayStation(
    id: 'Q03', name: 'Ocean Pkwy',
    northboundId: 'Q03N', southboundId: 'Q03S',
    lat: 40.576127, lng: -73.968312,
    lines: ['N', 'Q'], sortIndex: 3,
  ),
  SubwayStation(
    id: 'Q02', name: 'Kings Hwy',
    northboundId: 'Q02N', southboundId: 'Q02S',
    lat: 40.579371, lng: -73.961942,
    lines: ['N', 'Q'], sortIndex: 4,
  ),
  SubwayStation(
    id: 'Q01', name: 'Avenue U',
    northboundId: 'Q01N', southboundId: 'Q01S',
    lat: 40.597473, lng: -73.952859,
    lines: ['N', 'Q'], sortIndex: 5,
  ),

  // ── R train Bay Ridge branch (southernmost) ──────────────────────────────
  SubwayStation(
    id: 'R45', name: '95 St',
    northboundId: 'R45N', southboundId: 'R45S',
    lat: 40.616622, lng: -74.030876,
    lines: ['R'], sortIndex: 10,
  ),
  SubwayStation(
    id: 'R44', name: '86 St',
    northboundId: 'R44N', southboundId: 'R44S',
    lat: 40.622687, lng: -74.028398,
    lines: ['R'], sortIndex: 20,
  ),
  SubwayStation(
    id: 'R43', name: '77 St',
    northboundId: 'R43N', southboundId: 'R43S',
    lat: 40.629742, lng: -74.025781,
    lines: ['R'], sortIndex: 30,
  ),
  SubwayStation(
    id: 'R42', name: 'Bay Ridge Av',
    northboundId: 'R42N', southboundId: 'R42S',
    lat: 40.634967, lng: -74.023377,
    lines: ['R'], sortIndex: 40,
  ),

  // ── N train Sea Beach branch ─────────────────────────────────────────────
  SubwayStation(
    id: 'N02', name: '8 Av',
    northboundId: 'N02N', southboundId: 'N02S',
    lat: 40.635064, lng: -73.988213,
    lines: ['N'], sortIndex: 42,
  ),
  SubwayStation(
    id: 'N04', name: '55 St',
    northboundId: 'N04N', southboundId: 'N04S',
    lat: 40.628745, lng: -73.997086,
    lines: ['N'], sortIndex: 44,
  ),
  SubwayStation(
    id: 'N06', name: 'Fort Hamilton Pkwy',
    northboundId: 'N06N', southboundId: 'N06S',
    lat: 40.618622, lng: -73.994449,
    lines: ['N'], sortIndex: 46,
  ),
  SubwayStation(
    id: 'N08', name: 'New Utrecht Av',
    northboundId: 'N08N', southboundId: 'N08S',
    lat: 40.608362, lng: -73.985719,
    lines: ['N', 'W'], sortIndex: 48,
  ),
  SubwayStation(
    id: 'N10', name: 'Bay Pkwy',
    northboundId: 'N10N', southboundId: 'N10S',
    lat: 40.600691, lng: -73.981913,
    lines: ['N'], sortIndex: 50,
  ),
  SubwayStation(
    id: 'N12', name: '86 St (Brooklyn)',
    northboundId: 'N12N', southboundId: 'N12S',
    lat: 40.592374, lng: -73.972099,
    lines: ['N'], sortIndex: 52,
  ),

  // ── 4th Ave local (R) + express (N) merge at 59 St ──────────────────────
  SubwayStation(
    id: 'R41', name: '59 St',
    northboundId: 'R41N', southboundId: 'R41S',
    lat: 40.641110, lng: -74.017817,
    lines: ['N', 'R'], sortIndex: 60,
  ),
  SubwayStation(
    id: 'R40', name: '53 St',
    northboundId: 'R40N', southboundId: 'R40S',
    lat: 40.645069, lng: -74.014034,
    lines: ['R'], sortIndex: 65,
  ),
  SubwayStation(
    id: 'R39', name: '45 St',
    northboundId: 'R39N', southboundId: 'R39S',
    lat: 40.648906, lng: -74.010117,
    lines: ['R'], sortIndex: 70,
  ),
  SubwayStation(
    id: 'R38', name: '36 St',
    northboundId: 'R38N', southboundId: 'R38S',
    lat: 40.655144, lng: -74.003549,
    lines: ['D', 'N', 'R'], sortIndex: 80,
  ),
  SubwayStation(
    id: 'R37', name: '25 St',
    northboundId: 'R37N', southboundId: 'R37S',
    lat: 40.660397, lng: -73.998040,
    lines: ['R'], sortIndex: 90,
  ),
  SubwayStation(
    id: 'R36', name: 'Union St',
    northboundId: 'R36N', southboundId: 'R36S',
    lat: 40.677316, lng: -73.983096,
    lines: ['R'], sortIndex: 100,
  ),
  SubwayStation(
    id: 'R35', name: '4 Av-9 St',
    northboundId: 'R35N', southboundId: 'R35S',
    lat: 40.670272, lng: -73.989779,
    lines: ['F', 'G', 'R'], sortIndex: 110,
  ),
  SubwayStation(
    id: 'R34', name: 'Smith-9 Sts',
    northboundId: 'R34N', southboundId: 'R34S',
    lat: 40.673584, lng: -73.995048,
    lines: ['F', 'G', 'R'], sortIndex: 115,
  ),
  SubwayStation(
    id: 'R33', name: 'Carroll St',
    northboundId: 'R33N', southboundId: 'R33S',
    lat: 40.680829, lng: -73.994003,
    lines: ['F', 'G', 'R'], sortIndex: 120,
  ),
  SubwayStation(
    id: 'R32', name: 'Bergen St',
    northboundId: 'R32N', southboundId: 'R32S',
    lat: 40.686145, lng: -73.990064,
    lines: ['F', 'G', 'R'], sortIndex: 125,
  ),
  SubwayStation(
    id: 'R31', name: 'Atlantic Av-Barclays Ctr',
    northboundId: 'R31N', southboundId: 'R31S',
    lat: 40.683666, lng: -73.977666,
    lines: ['B', 'D', 'N', 'Q', 'R'], sortIndex: 130,
  ),

  // ── Manhattan (R/N/Q/W shared trunk) ─────────────────────────────────────
  SubwayStation(
    id: 'R30', name: 'DeKalb Av',
    northboundId: 'R30N', southboundId: 'R30S',
    lat: 40.690635, lng: -73.981824,
    lines: ['B', 'D', 'N', 'Q', 'R'], sortIndex: 140,
  ),
  SubwayStation(
    id: 'R29', name: 'Jay St-MetroTech',
    northboundId: 'R29N', southboundId: 'R29S',
    lat: 40.692404, lng: -73.985063,
    lines: ['A', 'C', 'F', 'R'], sortIndex: 150,
  ),
  SubwayStation(
    id: 'R28', name: 'City Hall',
    northboundId: 'R28N', southboundId: 'R28S',
    lat: 40.710690, lng: -74.008588,
    lines: ['N', 'Q', 'R', 'W'], sortIndex: 160,
  ),
  SubwayStation(
    id: 'R27', name: 'Cortlandt St',
    northboundId: 'R27N', southboundId: 'R27S',
    lat: 40.711835, lng: -74.011909,
    lines: ['R', 'W'], sortIndex: 165,
  ),
  SubwayStation(
    id: 'R26', name: 'Rector St',
    northboundId: 'R26N', southboundId: 'R26S',
    lat: 40.707557, lng: -74.013168,
    lines: ['R', 'W'], sortIndex: 170,
  ),
  SubwayStation(
    id: 'R25', name: 'Whitehall St-South Ferry',
    northboundId: 'R25N', southboundId: 'R25S',
    lat: 40.703087, lng: -74.012994,
    lines: ['R', 'W'], sortIndex: 175,
  ),
  SubwayStation(
    id: 'R23', name: 'Canal St',
    northboundId: 'R23N', southboundId: 'R23S',
    lat: 40.718092, lng: -74.000082,
    lines: ['N', 'Q', 'R', 'W'], sortIndex: 180,
  ),
  SubwayStation(
    id: 'R22', name: 'Prince St',
    northboundId: 'R22N', southboundId: 'R22S',
    lat: 40.724876, lng: -73.997925,
    lines: ['N', 'Q', 'R', 'W'], sortIndex: 185,
  ),
  SubwayStation(
    id: 'R21', name: '8 St-NYU',
    northboundId: 'R21N', southboundId: 'R21S',
    lat: 40.730328, lng: -73.992629,
    lines: ['N', 'Q', 'R', 'W'], sortIndex: 190,
  ),
  SubwayStation(
    id: 'R20', name: '14 St-Union Sq',
    northboundId: 'R20N', southboundId: 'R20S',
    lat: 40.734789, lng: -73.996786,
    lines: ['L', 'N', 'Q', 'R', 'W', '4', '5', '6'], sortIndex: 200,
  ),
  SubwayStation(
    id: 'R19', name: '23 St',
    northboundId: 'R19N', southboundId: 'R19S',
    lat: 40.739864, lng: -73.993736,
    lines: ['N', 'Q', 'R', 'W'], sortIndex: 210,
  ),
  SubwayStation(
    id: 'R18', name: '28 St',
    northboundId: 'R18N', southboundId: 'R18S',
    lat: 40.744081, lng: -73.988951,
    lines: ['N', 'Q', 'R', 'W'], sortIndex: 215,
  ),
  SubwayStation(
    id: 'R17', name: '34 St-Herald Sq',
    northboundId: 'R17N', southboundId: 'R17S',
    lat: 40.749567, lng: -73.987975,
    lines: ['B', 'D', 'F', 'M', 'N', 'Q', 'R', 'W'], sortIndex: 220,
  ),
  SubwayStation(
    id: 'R16', name: 'Times Sq-42 St',
    northboundId: 'R16N', southboundId: 'R16S',
    lat: 40.754672, lng: -73.986754,
    lines: ['1', '2', '3', '7', 'A', 'C', 'E', 'N', 'Q', 'R', 'S', 'W'], sortIndex: 230,
  ),
  SubwayStation(
    id: 'R15', name: '49 St',
    northboundId: 'R15N', southboundId: 'R15S',
    lat: 40.759901, lng: -73.984139,
    lines: ['N', 'Q', 'R', 'W'], sortIndex: 240,
  ),
  SubwayStation(
    id: 'R14', name: '57 St-7 Av',
    northboundId: 'R14N', southboundId: 'R14S',
    lat: 40.764664, lng: -73.980658,
    lines: ['N', 'Q', 'R', 'W'], sortIndex: 250,
  ),
  SubwayStation(
    id: 'R13', name: '5 Av-59 St',
    northboundId: 'R13N', southboundId: 'R13S',
    lat: 40.764811, lng: -73.973347,
    lines: ['N', 'Q', 'R', 'W'], sortIndex: 260,
  ),
  SubwayStation(
    id: 'R11', name: 'Lexington Av-63 St',
    northboundId: 'R11N', southboundId: 'R11S',
    lat: 40.768141, lng: -73.967086,
    lines: ['F', 'N', 'Q', 'R', 'W'], sortIndex: 270,
  ),

  // ── Queens (N/W via Queensboro Plaza) ────────────────────────────────────
  SubwayStation(
    id: 'D44', name: 'Queensboro Plaza',
    northboundId: 'D44N', southboundId: 'D44S',
    lat: 40.750582, lng: -73.940202,
    lines: ['N', 'Q', 'W'], sortIndex: 280,
  ),
  SubwayStation(
    id: 'D43', name: 'Astoria Blvd',
    northboundId: 'D43N', southboundId: 'D43S',
    lat: 40.770258, lng: -73.930729,
    lines: ['N', 'W'], sortIndex: 290,
  ),
  SubwayStation(
    id: 'D42', name: 'Astoria-Ditmars Blvd',
    northboundId: 'D42N', southboundId: 'D42S',
    lat: 40.775036, lng: -73.912034,
    lines: ['N', 'W'], sortIndex: 300,
  ),
];
