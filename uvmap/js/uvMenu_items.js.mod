
var groups = [];

groups = [
    {
      "sName": "globalirgrid",
      "grpName": "Satellite",
      "value": 21,
      "type" : "group",
      "visible" : true,
      "single" : true,
      "items": [
          {
              "layerName": "Global IR Satellite", "value": 0, "type": "check", "checked": false,
              layerType: "", needsVT: false, isGraphic: false,
              "product": "globalirgrid", setting: { opacity: true },"visible": true
          }
      ]
  },
  {
      "sName": "compradarcontours",
      "grpName": "Radar",
      "value": 31,
      "type" : "group",
      "visible" : true,
      "single" : true,
      "items": [
          {
              "layerName": "U.S. Radar Composite", "value": 11, "type": "check", "checked": false,
               layerType: "", needsVT: false, isGraphic: false,
              "product": "compradarcontours", setting: { opacity: true },"visible": true
          }

      ]
  },
  {    
      "sName" : "sigwx",
      "grpName" : "SigWx",
      "value" : 11,
      "type" : "group",
      "visible" : true,
      
      "items" : [
            { 
                "layerName": "None","type": "radio", "value": 70, "radiogroup": "prog", "checked": true,
                "product": "none"
            },
            {
                "layerName": "High Level Prog", "value": 75, layerType: "", needsVT: true,
                isGraphic: false, "type": "radio", "radiogroup": "prog", "checked": false,
                "product": "highlevel_symbols_tile", setting: { opacity: true, validTime: true },"visible": true
            },
            {
                "layerName": "Low Level Prog", "value": 80, layerType: "", needsVT: true,
                isGraphic: false, "type": "radio", "radiogroup": "prog", "checked": false,
                "product": "lowlevel_symbols_tile", setting: { opacity: true, validTime: true },"visible": true
            },
            {
                "layerName": "Surface Prog", "value": 85, layerType: "", needsVT: true,
                isGraphic: false, "type": "radio", "radiogroup": "prog", "checked": false,
                "product": "surface_symbols_tile", setting: { opacity: true, validTime: true }, "visible": true
            }
        ]
    },
   
    {
      "sName" : "model",
      "grpName" : "Model Layers",
      "value" : 71,
       "type" : "group",
      "visible" : true,
            "items": [
         
            {
                "layerName": "Precipitation", "value": 90, "type": "check", "checked": false,
                layerType: "", needsVT: true, isGraphic: true,
                "product": "precip_tile", setting: { opacity: true, validTime: true },"visible":true
            },
            {
                "layerName": "Convective Precipitation", "value": 95, "type": "check", "checked": false,
                layerType: "", needsVT: true, isGraphic: true,
                "product": "convec_precip_tile", setting: { opacity: true, validTime: true },"visible": true
            },
            {
                "layerName": "Winds/Temperatures Aloft", "value": 100, "type": "check", "checked": false,
                "layerType": "", "needsVT": true, isGraphic: true,
                "product": "wind_tile", setting: { opacity: true, flightLevel: true, validTime: true }, "visible":true
            },
            {
                "layerName": "Fog", "value": 105, "type": "check", "checked": false,
                layerType: "", needsVT: true, isGraphic: true,
                "product": "fog_tile", setting: { opacity: true, validTime: true }, "visible":true
            },
            {
                "layerName": "Turbulence", "value": 110, "type": "check", "checked": false,
                layerType: "", needsVT: true, isGraphic: true,
                "product": "turbulence_tile", setting: { opacity: true, flightLevel: true, validTime: true }, "visible":true
            },
            {
                "layerName": "Icing", "value": 115, "type": "check", "checked": false,
                layerType: "", needsVT: true, isGraphic: true,
                "product": "icing_tile", setting: { opacity: true, flightLevel: true, validTime: true }
            },
            {
                "layerName": "Surface Contours", "value": 120, "type": "check", "checked": false,
                layerType: "", needsVT: true, isGraphic: true,
                "product": "surface_contours_tile", setting: { opacity: true, validTime: true }
            },
            {
                "layerName": "Vorticity", "value": 125, "type": "check", "checked": false,
                layerType: "", needsVT: true, isGraphic: true,
                "product": "vorticity_tile", setting: { opacity: true, flightLevel: true, validTime: true }, "visible":true
            },
            {
                "layerName": "Relative Humidity", "value": 130, "type": "check", "checked": false,
                layerType: "", needsVT: true, isGraphic: true,
                "product": "rh_tile", setting: { opacity: true, flightLevel: true, validTime: true }, "visible":true
            },
            {
                "layerName": "Temperature", "value": 135, "type": "check", "checked": false,
                layerType: "", needsVT: true, isGraphic: true,
                "product": "temp_tile", setting: { opacity: true, flightLevel: true, validTime: true }, "visible":true
            },
            {
                "layerName": "GeoHeight", "value": 140, "type": "check", "checked": false,
                layerType: "", needsVT: true, isGraphic: true,
                "product": "height_tile", setting: { opacity: true, flightLevel: true, validTime: true }, "visible":true
            },
            {
                "layerName": "Vector", "value": 145, "type": "check", "checked": false,
                "layerType": "", "needsVT": true, isGraphic: true,
                "product": "vector_tile", setting: { opacity: true, flightLevel: true, validTime: true }, "visible":true
            }
        ]
    },
    {  
      "sName" : "AirsigmetsDB",
      "grpName" : "U.S. SigMets",
      "value" : 91, 
      "type" : "group",
      "visible" : true,
      "items": [

        {
            "layerName": "Convective", "value": 200, "type": "check", "checked": false,
            "layerNameFull": "USSigmetConvective", layerType: "kml", needsVT: false, isGraphic: false,
            "product": ["convective"]
        },
        {
            "layerName": "Turbulence", "value": 210, "type": "check", "checked": false,
            "layerNameFull": "USSigmetTurbulence", layerType: "kml", needsVT: false, isGraphic: false,
            "product": ["turbulence"]
        },
        {
            "layerName": "Icing", "value": 220, "type": "check", "checked": false,
            "layerNameFull": "USSigmetIcing", layerType: "kml", needsVT: false, isGraphic: false,
            "product": ["icing"]
        },
        {
            "layerName": "Tropical Cyclone", "value": 230, "type": "check", "checked": false,
            "layerNameFull": "USSigmetTropicalCyclone", layerType: "kml", needsVT: false, isGraphic: false,
            "product": ["TC"]
        },
        {
            "layerName": "Volcanic Ash", "value": 240, "type": "check", "checked": false,
            "layerNameFull": "USSigmetVolcanicAsh", layerType: "kml", needsVT: false, isGraphic: false,
            "product": ["VA"]
        },
        {
            "layerName": "Dust/Sandstorm", "value": 250, "type": "check", "checked": false,
            "layerNameFull": "USSigmetDustSandstorm", layerType: "kml", needsVT: false, isGraphic: false,
            "product": ["DS", "SS"]
        }

      ]
    },
    {  
      "sName" : "Airsigmets",
      "grpName" : "U.S. AirMets",
      "value" : 101, 
      "type" : "group",
      "visible" : true,
      "items": [
        {
            "layerName": "Turbulence Hi", "value": 260, "type": "check", "checked": false,
            "layerNameFull": "USAirmetTurbulenceHi", layerType: "kml", needsVT: false, isGraphic: false,
            "product": ["turb-hi"]
        },
        {
            "layerName": "Turbulence Low", "value": 270, "type": "check", "checked": false,
            "layerNameFull": "USAirmetTurbulenceLow", layerType: "kml", needsVT: false, isGraphic: false,
            "product": ["turb-lo"]
        },
        {
            "layerName": "Icing", "value": 280, "type": "check", "checked": false,
            "layerNameFull": "USAirmetIcing", layerType: "kml", needsVT: false, isGraphic: false,
            "product": ["icing"]
        },
        {
            "layerName": "LLWS", "value": 290, "type": "check", "checked": false,
            "layerNameFull": "USAirmetLLWS", layerType: "kml", needsVT: false, isGraphic: false,
            "product": ["llws"]
        },
        {
            "layerName": "IFR", "value": 300, "type": "check", "checked": false,
            "layerNameFull": "USAirmetIFR", layerType: "kml", needsVT: false, isGraphic: false,
            "product": ["ifr"]
        },
        {
            "layerName": "SFC Winds", "value": 310, "type": "check", "checked": false,
            "layerNameFull": "USAirmetSFCWinds", layerType: "kml", needsVT: false, isGraphic: false,
            "product": ["sfc-wind"]
        },
        {
            "layerName": "Mountain Obscuration", "value": 320, "type": "check", "checked": false,
            "layerNameFull": "USAirmetMountainObscuration", layerType: "kml", needsVT: false, isGraphic: false,
            "product": ["mtn"]
        },
        {
            "layerName": "Freezing Levels", "value": 330, "type": "check", "checked": false,
            "layerNameFull": "USAirmetFreezingLevels", layerType: "kml", needsVT: false, isGraphic: false,
            "product": ["fzlvl"]
        }

      ]
    },
    {  
      "sName" : "InternationalSigmets",
      "grpName" : "Intl SigMets",
      "value" : 81, 
      "type" : "group",
      "visible" : true,
      "items": [    
        {
            "layerName": "TS/TSGR", "value": 340, "type": "check", "checked": false,
            "layerNameFull": "InternationalSigmetTSTSGR", layerType: "kml", needsVT: false, isGraphic: false,
            "product": ["TS"] //, "TSGR"
        },
        {
            "layerName": "Turbulence", "value": 350, "type": "check", "checked": false,
            "layerNameFull": "InternationalSigmetTurbulence", layerType: "kml", needsVT: false, isGraphic: false,
            "product": ["TURB"]
        },
        {
            "layerName": "Icing", "value": 360, "type": "check", "checked": false,
            "layerNameFull": "InternationalSigmetIcing", layerType: "kml", needsVT: false, isGraphic: false,
            "product": ["ICING"]
        },
        {
            "layerName": "LLWS", "value": 370, "type": "check", "checked": false,
            "layerNameFull": "InternationalSigmetLLWS", layerType: "kml", needsVT: false, isGraphic: false,
            "product": ["LLWS"]
        },
        {
            "layerName": "Mountain Wave", "value": 380, "type": "check", "checked": false,
            "layerNameFull": "InternationalSigmetMountainWave", layerType: "kml", needsVT: false, isGraphic: false,
            "product": ["MTW"]
        },
        {
            "layerName": "Tropical Cyclone", "value": 390, "type": "check", "checked": false,
            "layerNameFull": "InternationalSigmetTropicalCyclone", layerType: "kml", needsVT: false, isGraphic: false,
            "product": ["TC"]
        },
        {
            "layerName": "Volcanic Ash", "value": 400, "type": "check", "checked": false,
            "layerNameFull": "InternationalSigmetVolcanicAsh", layerType: "kml", needsVT: false, isGraphic: false,
            "product": ["VA"]
        },
        {
            "layerName": "Dust/Sandstorm", "value": 410, "type": "check", "checked": false,
            "layerNameFull": "InternationalSigmetDustSandstorm", layerType: "kml", needsVT: false, isGraphic: false,
            "product": ["SS"] //product": ["SS", "DS"]
        },
        {
            "layerName": "Radioactive Cloud", "value": 420, "type": "check", "checked": false,
            "layerNameFull": "InternationalSigmetRadioactivecloud", layerType: "kml", needsVT: false, isGraphic: false,
            "product": ["RDOACTCLD"]
        }

      ]
    },
     {  
      "sName" : "pireps",
      "grpName" : "PIREPs",
      "value" : 701, 
      "type" : "group",
      "visible" : true,
      "items": [  
        {
            "layerName": "PIREPs", "value": 711, "type": "check", "checked": false,
            layerType: "", needsVT: true, isGraphic: true,
            "product": "pireps"
        },
      ]
    },
      
    {  
      "sName" : "base_map",
      "grpName" : "Base Map",
      "value" : 61, 
      "type" : "group",
      "visible" : true,
      "items": [  
        {
            "layerName": "Satellite", "value": 611, "type": "radio", "radiogroup": "baseMap",
            "checked": true, "mapType": "SATELLITE", "visible": true
        },
        {
            "layerName": "Hybrid", "value": 612, "type": "radio", "radiogroup": "baseMap",
            "checked": false, "mapType": "HYBRID", "visible": true
        },
        {
            "layerName": "Roadmap", "value": 613, "type": "radio", "radiogroup": "baseMap",
            "checked": false, "mapType": "ROADMAP", "visible": true
        },
        {
            "layerName": "Terrain", "value": 614, "type": "radio", "radiogroup": "baseMap",
            "checked": false, "mapType": "TERRAIN", "visible": true
        }
      ]
    }  
];
// for mapType use  : map.setMapTypeId(google.maps.MapTypeId.HYBRID);
