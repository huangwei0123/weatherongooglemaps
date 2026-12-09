var layers = {};

layers = {
    "model": {
        "maxZoom": 7,
        "minZoom": 2,
        "layerDuration": ((6 * 3600) - 1),
        "tilesize": 256
    },
    "sigWx": {
        "maxZoom": 5,
        "minZoom": 2,
        "layerDuration": ((6 * 3600) - 1),
        "tilesize": 256
    },
    "WDT": {
        "globalirgrid": {
            "maxZoom": 5,
            "minZoom": 2,
            "layerDuration": ((30 * 60) - 1),
            "tilesize": 256
        },
        "compradarcontours": {
            "maxZoom": 5,
            "minZoom": 2,
            "layerDuration": ((5 * 60) - 1),
            "tilesize": 256
        }
    },
    "pireps": {
        "layerDuration": (4 * 3600)
    }

}

var params = {};

params = {
	"wxHost": "http://weather.universalweather.net",
	"wxTileHost": "https://wxtiles.universalweather.com",
	"yqlUrl": "https://query.yahooapis.com/v1/public/yql",
	"mediaServer": "http://origin2.universalweather.net"
}