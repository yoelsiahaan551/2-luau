-- Lake Toba Geographic Configuration (v3: Wider Lake 9.0 m/stud, 1.65x Vert, Central Samosir Spawn, OSM Houses)
local GeographicConfig = {
    BaseScaleMetersPerStud = 10.0,
    HorizontalScaleMetersPerStud = 9.0,           -- +48% wider lake water vs v2!
    VerticalExaggeration = 1.65,
    VerticalScaleMetersPerStud = 6.0606060606,    -- 1.65x taller hills relative to 1:10
    VoxelSizeStuds = 4.0,
    UTMZone = 47,
    UTMHemisphere = "N",
    EPSG = "EPSG:32647",
    OriginEasting = 481280.0,
    OriginNorthing = 291840.0,
    OriginLatitude = 2.640338,
    OriginLongitude = 98.831591,
    ReferenceLakeElevationMeters = 901.00,
    WidthStuds = 10240,
    DepthStuds = 9472,
    MinXStuds = -5120,
    MaxXStuds = 5120,
    MinZStuds = -4352,
    MaxZStuds = 5120,
}
return GeographicConfig
