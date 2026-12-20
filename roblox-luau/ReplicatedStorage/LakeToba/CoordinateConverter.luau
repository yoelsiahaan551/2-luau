-- Bidirectional Geographic Coordinate Converter for Mount Toba (v2)
-- WGS84 (Lat, Lon, Elev m) <-> UTM Zone 47N (E, N) <-> Roblox Vector3 (X, Y, Z)

local GeographicConfig = require(script.Parent.GeographicConfig)

local CoordinateConverter = {}

local A = 6378137.0
local F = 1.0 / 298.257223563
local E2 = F * (2.0 - F)
local EP2 = E2 / (1.0 - E2)
local K0 = 0.9996
local LON0 = math.rad(99.0)
local FALSE_EASTING = 500000.0

function CoordinateConverter.LatLonToUTM47N(latDeg: number, lonDeg: number): (number, number)
    local lat = math.rad(latDeg)
    local lon = math.rad(lonDeg)
    local sinLat, cosLat, tanLat = math.sin(lat), math.cos(lat), math.tan(lat)
    local N = A / math.sqrt(1.0 - E2 * sinLat * sinLat)
    local T = tanLat * tanLat
    local C = EP2 * cosLat * cosLat
    local AA = cosLat * (lon - LON0)
    local e4 = E2 * E2
    local e6 = e4 * E2
    local M = A * (
        (1.0 - E2 / 4.0 - 3.0 * e4 / 64.0 - 5.0 * e6 / 256.0) * lat
        - (3.0 * E2 / 8.0 + 3.0 * e4 / 32.0 + 45.0 * e6 / 1024.0) * math.sin(2.0 * lat)
        + (15.0 * e4 / 256.0 + 45.0 * e6 / 1024.0) * math.sin(4.0 * lat)
        - (35.0 * e6 / 3072.0) * math.sin(6.0 * lat)
    )
    local easting = FALSE_EASTING + K0 * N * (
        AA + (1.0 - T + C) * (AA ^ 3) / 6.0
        + (5.0 - 18.0 * T + T * T + 72.0 * C - 58.0 * EP2) * (AA ^ 5) / 120.0
    )
    local northing = K0 * (
        M + N * tanLat * (
            (AA ^ 2) / 2.0
            + (5.0 - T + 9.0 * C + 4.0 * C * C) * (AA ^ 4) / 24.0
            + (61.0 - 58.0 * T + T * T + 600.0 * C - 330.0 * EP2) * (AA ^ 6) / 720.0
        )
    )
    return easting, northing
end

function CoordinateConverter.UTM47NToLatLon(easting: number, northing: number): (number, number)
    local x = easting - FALSE_EASTING
    local y = northing
    local e1 = (1.0 - math.sqrt(1.0 - E2)) / (1.0 + math.sqrt(1.0 - E2))
    local e4 = E2 * E2
    local e6 = e4 * E2
    local M = y / K0
    local mu = M / (A * (1.0 - E2 / 4.0 - 3.0 * e4 / 64.0 - 5.0 * e6 / 256.0))
    local phi1 = mu
        + (3.0 * e1 / 2.0 - 27.0 * (e1 ^ 3) / 32.0) * math.sin(2.0 * mu)
        + (21.0 * (e1 ^ 2) / 16.0 - 55.0 * (e1 ^ 4) / 32.0) * math.sin(4.0 * mu)
        + (151.0 * (e1 ^ 3) / 96.0) * math.sin(6.0 * mu)
        + (1097.0 * (e1 ^ 4) / 512.0) * math.sin(8.0 * mu)
    local sinP, cosP, tanP = math.sin(phi1), math.cos(phi1), math.tan(phi1)
    local C1, T1 = EP2 * cosP * cosP, tanP * tanP
    local N1 = A / math.sqrt(1.0 - E2 * sinP * sinP)
    local R1 = A * (1.0 - E2) / ((1.0 - E2 * sinP * sinP) ^ 1.5)
    local D = x / (N1 * K0)
    local lat = phi1 - (N1 * tanP / R1) * (
        (D ^ 2) / 2.0
        - (5.0 + 3.0 * T1 + 10.0 * C1 - 4.0 * C1 * C1 - 9.0 * EP2) * (D ^ 4) / 24.0
        + (61.0 + 90.0 * T1 + 298.0 * C1 + 45.0 * T1 * T1 - 252.0 * EP2 - 3.0 * C1 * C1) * (D ^ 6) / 720.0
    )
    local lon = LON0 + (
        D - (1.0 + 2.0 * T1 + C1) * (D ^ 3) / 6.0
        + (5.0 - 2.0 * C1 + 28.0 * T1 - 3.0 * C1 * C1 + 8.0 * EP2 + 24.0 * T1 * T1) * (D ^ 5) / 120.0
    ) / cosP
    return math.deg(lat), math.deg(lon)
end

function CoordinateConverter.UTMToRoblox(easting: number, northing: number, elevationMeters: number?): Vector3
    local hScale = GeographicConfig.HorizontalScaleMetersPerStud
    local vScale = GeographicConfig.VerticalScaleMetersPerStud
    local elev = elevationMeters or GeographicConfig.ReferenceLakeElevationMeters
    local x = (easting - GeographicConfig.OriginEasting) / hScale
    local z = -(northing - GeographicConfig.OriginNorthing) / hScale
    local y = (elev - GeographicConfig.ReferenceLakeElevationMeters) / vScale
    return Vector3.new(x, y, z)
end

function CoordinateConverter.RobloxToUTM(pos: Vector3): (number, number, number)
    local hScale = GeographicConfig.HorizontalScaleMetersPerStud
    local vScale = GeographicConfig.VerticalScaleMetersPerStud
    local easting = GeographicConfig.OriginEasting + pos.X * hScale
    local northing = GeographicConfig.OriginNorthing - pos.Z * hScale
    local elevation = GeographicConfig.ReferenceLakeElevationMeters + pos.Y * vScale
    return easting, northing, elevation
end

function CoordinateConverter.GPSToRoblox(latDeg: number, lonDeg: number, elevationMeters: number?): Vector3
    local e, n = CoordinateConverter.LatLonToUTM47N(latDeg, lonDeg)
    return CoordinateConverter.UTMToRoblox(e, n, elevationMeters)
end

function CoordinateConverter.RobloxToGPS(pos: Vector3): (number, number, number)
    local e, n, elev = CoordinateConverter.RobloxToUTM(pos)
    local lat, lon = CoordinateConverter.UTM47NToLatLon(e, n)
    return lat, lon, elev
end

return CoordinateConverter
