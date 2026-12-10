
        mainMap =null;
        
        UWAMap = function (targetId) {
            this.WaypointPopupInfo = ko.observable();
            this.map = null;
            this.targetId = targetId;
            this.layers = [];
            this.mapOptions = {};
            this.layerOptions = {};
            this.mediaApiBaseUrl = "https://origin2.universalweather.net/Api/";
            this.natTrackElement = [];
            this.mapElements = [];
            this.bounds = new google.maps.LatLngBounds();
            this.weatherLayerOptions = {};
            this.weatherLayers = [];
            this.selectedWeatherLayersSettings = [];
            this.restaurantSearchBox = null;


            this.getMapDefultOptions = function () {
                return { center: new google.maps.LatLng(0, 0), mapTypeId: google.maps.MapTypeId.SATELLITE, zoom: 2, minZoom: 2, mapTypeControl: false, streetViewControl: false, zoomControlOptions: {
        position: google.maps.ControlPosition.RIGHT_TOP
    }, };
            };

            this.getWeatherLayerDefaultOptions = function () {
                return { product: "", opacity: 1, isGraphicServer: false, validTime: null, flightLevel: null, layerNumber: 1, type: "tiles", group: null, stationId: null, stormId: null };
            };

            this.getLatLngMapObject = function (lat, log) {
                return new google.maps.LatLng(lat, log);
            };

            this.getTypeMapObject = function (type) {
                switch (type) {
                    case "satellite":
                        return google.maps.MapTypeId.SATELLITE;
                    case "road":
                        return google.maps.MapTypeId.ROADMAP;
                    default:
                        return google.maps.MapTypeId.SATELLITE;
                }
            };

            var getMidPointBetweenTwoPoints = function (latitude1, longitude1, latitude2, longitude2) {

                var DEG_TO_RAD = Math.PI / 180;     // To convert degrees to radians.
                // Convert latitude and longitudes to radians:
                var lat1 = latitude1 * DEG_TO_RAD;
                var lat2 = latitude2 * DEG_TO_RAD;
                var lng1 = longitude1 * DEG_TO_RAD;
                var dLng = (longitude2 - longitude1) * DEG_TO_RAD;  // Diff in longtitude.

                // Calculate mid-point:
                var bx = Math.cos(lat2) * Math.cos(dLng);
                var by = Math.cos(lat2) * Math.sin(dLng);
                var lat = Math.atan2(
                    Math.sin(lat1) + Math.sin(lat2),
                    Math.sqrt((Math.cos(lat1) + bx) * (Math.cos(lat1) + bx) + by * by));
                var lng = lng1 + Math.atan2(by, Math.cos(lat1) + bx);

                return new google.maps.LatLng(lat / DEG_TO_RAD, lng / DEG_TO_RAD);
            };

            this.updateMapOptions = function (options) {

                if (options.center == undefined) {
                    options.center = this.getLatLngMapObject();
                } else {
                    var centerlatLngPoints = options.center;
                    options.center = this.getLatLngMapObject(centerlatLngPoints.Latitude, centerlatLngPoints.Longitude);
                }
                if (options.mapTypeId == undefined) {
                    options.mapTypeId = this.getTypeMapObject();
                } else {
                    options.mapTypeId = this.getTypeMapObject(options.mapTypeId);
                }

                if (options.zoom == undefined)
                    options.zoom = 2;
                if (options.minZoom == undefined)
                    options.minZoom = 2;
                if (options.mapTypeControl == undefined)
                    options.mapTypeControl = false;
                if (options.streetViewControl == undefined)
                    options.streetViewControl = false;

                this.mapOptions = options;
            };

            this.getMarkerImage = function (txt, type) {

                switch (type) {
                    case "airport":
                        return this.mediaApiBaseUrl + 'marker/icaoroute?code=' + $.trim(txt) + '&weather=null&Scale=70&alt=y';
                    case "route":
                        return this.mediaApiBaseUrl + 'marker/icaoroute?code=' + $.trim(txt) + '&weather=null&Scale=70&alt=y';
                    case "alternate":
                        return this.mediaApiBaseUrl + 'marker/icaomarker?code=' + $.trim(txt) + '&weather=null&Scale=80&alt=y';
                    case "alternatepin":
                        return this.mediaApiBaseUrl + 'marker/locationpin?weather=null&Scale=70&alt=y';
                    case "fbonetwork":
                        return this.mediaApiBaseUrl + 'marker/fbomarker?Scale=70';
                    case "universallocation":
                        return this.mediaApiBaseUrl + 'marker/uwamarker?Scale=70';
                    case "waypoint":
                        return new google.maps.MarkerImage(this.mediaApiBaseUrl + 'marker/waypoint?Scale=' + 50, new google.maps.Size(32, 32), new google.maps.Point(0, 0), new google.maps.Point(5, 5));
                    case "registry":
                        return new google.maps.MarkerImage(this.mediaApiBaseUrl + 'aircraft/get?degree=' + -20 + '&scale=' + 30, null, new google.maps.Point(0, 0), new google.maps.Point(18, 18));
                    default:
                        return null;
                }
            };

            this.getMapCircle = function (center, circleradius, color) {
                return new google.maps.Circle({
                    strokeColor: color, strokeOpacity: 1, strokeWeight: 2, fillColor: 'transparent', fillOpacity: 0, center: center, radius: circleradius // nm in metres
                });
            };

            this.getMapMarker = function (position, txt, type, zIndexValue) {
                return new google.maps.Marker({
                    position: position, icon: this.getMarkerImage(txt, type), zIndex: zIndexValue, optimized: false
                });
            };

            this.getMapRoute = function (isSolid, color, opacity, weight, geodesic, segment) {

                if (!isSolid) {
                    return new google.maps.Polyline({
                        path: segment, strokeColor: color, strokeOpacity: 0, strokeWeight: weight, geodesic: geodesic,
                        icons: [{
                            icon: { path: 'M 0,-1 0,1', strokeOpacity: opacity, scale: 4 },
                            offset: '0',
                            repeat: '20px'
                        }]
                    });
                }
                else {

                    return new google.maps.Polyline({
                        path: segment, strokeColor: color, strokeOpacity: opacity, strokeWeight: weight, geodesic: geodesic
                    });
                }

            };

            this.getLayerDefaultOptions = function () {
                return {
                    marker: true,
                    markerOptions: {
                        imageType: "airport",
                        waypoints: false,
                        registry: false,
                        waypointClick: true,
                        waypointModalName: ""
                    },

                    circle: false,
                    circleOptions: {
                        color: "#0099FF",
                        redius: 100
                    },

                    route: false,
                    routeOptions: {
                        color: "#0099FF",
                        label: false,
                        solid: true
                    },
                    center: false,
                    centerOptions: {
                        point: "",
                        latlng: { lat: 0, lng: 0 },
                        imageType: "default"
                    },

                    zoom: 13,
                    bound: false
                };
            }

            this.updateLayerOptions = function (options) {
                this.layerOptions = options;
            };

            this.addMapElement = function (elements) {

                for (var i = 0; i <= elements.length - 1; i++) {
                    if (elements[i] != undefined) {
                        elements[i].setMap(this.map);
                        this.mapElements.push(elements[i]);
                    }
                }
            };

            this.removeMapElement = function (elements) {

                for (var i = 0; i <= elements.length - 1; i++) {
                    if (elements[i] != undefined) {
                        elements[i].setMap(null);
                    }
                }
            };

            this.getMapLabel = function (text, position, bgcolor, textColor, left, top) {

                return new InfoBox({
                    content: "&nbsp;" + $.trim(text) + "&nbsp;",
                    disableAutoPan: true,
                    pixelOffset: new google.maps.Size(left, top),
                    position: position,
                    closeBoxURL: "",
                    pane: "floatPane",
                    enableEventPropagation: true,
                    boxStyle: { background: bgcolor, textAlign: "center", color: textColor, fontSize: "8pt", opacity: 1 }
                });
            };

            this.getNATsMidPoint = function (segment) {
                var index = Math.round((segment.length / 2));
                return getMidPointBetweenTwoPoints(segment[index - 1].lat(), segment[index - 1].lng(), segment[index].lat(), segment[index].lng())
            };

            this.ConvertDecimalToDirection = function (pointLatitude, pointLongitude) {
                var latitude;
                var longitude;

                if (pointLatitude < 0) {
                    latitude = pointLatitude.toFixed(3);
                    latitude = latitude.toString().replace("-", "S");
                }
                else {
                    latitude = pointLatitude.toFixed(3);
                    latitude = "N" + latitude;
                }

                if (pointLongitude < 0) {
                    longitude = pointLongitude.toFixed(3);
                    longitude = longitude.toString().replace("-", "W");
                }
                else {
                    longitude = pointLongitude.toFixed(3);
                    longitude = "E" + longitude;
                }

                return latitude + ", " + longitude;
            }

            this.BuildTileURL = function (product, isUwaGraphics, zoom, x, y, hours, flightLevel) {

                var weatherTilesApiServerUrl = "http://wxtiles.universalweather.com/api/tile/tilemapdata";

                if (isUwaGraphics)
                    weatherTilesApiServerUrl = "http://wxtiles.universalweather.com/api/tile/uwagraphics";

                weatherTilesApiServerUrl += '?product=' + product
                        + '&zoomLevel=' + zoom
                        + '&x=' + ncoord.x
                        + '&y=' + ncoord.y;

                if (hours != null)
                    weatherTilesApiServerUrl += '&validTime=' + hours;

                if (flightLevel != null)
                    weatherTilesApiServerUrl += '&flightLevel=FL' + flightLevel;


                weatherTilesApiServerUrl += '&bogus=00001111'
                       + '&ext=.png';

                return weatherTilesApiServerUrl;
            }

            this.mapLabelControlDiv = function (controlDiv, map, text) {
                controlDiv.style.padding = '5px';
                var controlUI = document.createElement('div');
                controlUI.style.backgroundColor = 'yellow';
                controlUI.style.borderStyle = 'none';
                controlUI.style.borderWidth = '0px';
                controlUI.style.cursor = 'pointer';
                controlUI.style.textAlign = 'center';
                controlUI.title = 'Globel Settings Weather Layers';
                controlDiv.appendChild(controlUI);
                var controlText = document.createElement('div');
                controlText.style.fontFamily = 'Arial,sans-serif';
                controlText.style.fontSize = '12px';
                controlText.style.paddingLeft = '4px';
                controlText.style.paddingRight = '4px';
                controlText.innerHTML = '<b>' + text + '</b>';
                controlUI.appendChild(controlText);
            }

            this.resizeMapEvent = function () {
                google.maps.event.trigger(this.map, 'resize');
            };
        };

        UWAMap.prototype.initializeMap = function (options) {
            if (options == undefined) {
                this.mapOptions = this.getMapDefultOptions();
            }
            else {
                this.updateMapOptions(options);
            }

            this.map = new google.maps.Map(document.getElementById(this.targetId), this.mapOptions);
          mainMap = this.map;
        };

        UWAMap.prototype.addLayer = function (name, inputCollection, arrOptions) {
            if (inputCollection == undefined)
                return;
            var layer = {};
            var inputLength = inputCollection.length;
            var layerElements = [];
            var segment = [];
            var position;
            var wayPointLabel;


            if (arrOptions == undefined)
                this.layerOptions = this.getLayerDefaultOptions();
            else
                this.updateLayerOptions(arrOptions);

            for (var i = 0; i < inputLength ; i++) {

                var detail = inputCollection[i];
                if (detail.Latitude == undefined || detail.Longitude == undefined)
                    detail = mapIcaoEntryNames[detail];
                if (detail == undefined)
                    return false;

                position = this.getLatLngMapObject(detail.Latitude, detail.Longitude);

                if (this.layerOptions.marker) {
                    var objMarker;
                    var options = this.layerOptions.markerOptions;

                    if (options.waypoints) {

                        if (i == 0 || i == (inputLength - 1)) {
                            objMarker = this.getMapMarker(position, detail.WaypointName, options.imageType, 1001);
                        } else {
                            var cObj = this;

                            objMarker = this.getMapMarker(position, "", "waypoint", 1001);
                            google.maps.event.addListener(objMarker, 'mouseover', (function (detail, objMarker, i) {
                                return function () {
                                    var waypointText;
                                    if (waypointModalName == "ActualRoute") {
                                        waypointText = cObj.ConvertDecimalToDirection(detail.Latitude, detail.Longitude);
                                    } else {
                                        waypointText = detail.WaypointName;
                                    }
                                    wayPointLabel = cObj.getMapLabel(waypointText, objMarker.position, "white", "black", 10, -20);
                                    wayPointLabel.open(this.map);
                                }
                            })(detail, objMarker, i));
                            google.maps.event.addListener(objMarker, 'mouseout', (function (objMarker, i) {
                                return function () {

                                    if (wayPointLabel != null)
                                        wayPointLabel.close();
                                }
                            })(objMarker, i));

                            if (options.waypointClick) {

                                var projectionOverlay = new google.maps.OverlayView();
                                projectionOverlay.draw = function () { };
                                projectionOverlay.setMap(cObj.map);

                                var waypointModalName = options.waypointModalName;
                                google.maps.event.addListener(objMarker, 'click', (function (waypointModalName, detail, objMarker, i) {
                                    return function () {
                                        cObj.WaypointPopupInfo(detail);

                                        var waypointProjectionOnMap = projectionOverlay.getProjection();
                                        var pixel = waypointProjectionOnMap.fromLatLngToContainerPixel(objMarker.position);
                                        var getX = pixel.toString().slice(1, -1).split(',')[1];
                                        var getY = pixel.toString().slice(1, -1).split(',')[0];

                                        if (waypointModalName == "ActualRoute") {
                                            var infoTitle = cObj.ConvertDecimalToDirection(detail.Latitude, detail.Longitude);
                                            common.showModal(infoTitle, '/handlebars/_ActualRouteWayPoint.html', cObj.WaypointPopupInfo(), 'way-point', null, true);
                                            $('#generalModal .modal-dialog').css({ top: (parseInt(getX) + 190) + 'px', left: (parseInt(getY) - 20) + 'px', marginLeft: '0' })
                                            $('#generalModal').on('hidden.bs.modal', function () {
                                                $('#generalModal .modal-dialog').css({ left: 'auto', top: 'auto', marginLeft: 'auto' })
                                            });
                                        }
                                        if (waypointModalName == "UVFiledRoute") {
                                            var infoTitle = detail.WaypointName;
                                            common.showModal(infoTitle, '/handlebars/_UVFiledRouteWayPoint.html', cObj.WaypointPopupInfo(), 'way-point', null, true);
                                            $('#generalModal .modal-dialog').css({ top: (parseInt(getX) + 190) + 'px', left: (parseInt(getY) - 20) + 'px', marginLeft: '0' })
                                            $('#generalModal').on('hidden.bs.modal', function () {
                                                $('#generalModal .modal-dialog').css({ left: 'auto', top: 'auto', marginLeft: 'auto' })
                                            });
                                        }
                                    }
                                })(waypointModalName, detail, objMarker, i));
                            }
                        }
                    }
                    else {
                        objMarker = this.getMapMarker(position, detail.ICAOName, options.imageType, 1001);
                    }

                    layerElements.push(objMarker);
                    this.bounds.extend(position);
                };

                if (this.layerOptions.circle) {
                    var options = this.layerOptions.circleOptions;
                    var circle = this.getMapCircle(position, options.redius, options.color);
                    layerElements.push(circle);
                    this.bounds.union(circle.getBounds());
                };
                segment.push(position);
            }

            if (this.layerOptions.route) {
                var options = this.layerOptions.routeOptions;
                var route = this.getMapRoute(options.solid, options.color, 1, 2, true, segment);
                layerElements.push(route);
            };

            if (inputLength > 1) {
                if (this.bounds != undefined)
                    this.map.fitBounds(this.bounds);
            } else {
                if (inputLength === 1) {
                    if (this.layerOptions.bound) {
                        if (this.layers.length >= 1) {
                            this.map.fitBounds(this.bounds);
                        } else {
                            this.map.setCenter(position);
                            if (this.layerOptions.zoom == undefined)
                                this.layerOptions.zoom = 13;
                            this.map.setZoom(this.layerOptions.zoom);
                        }
                    }
                    else {
                        this.map.setCenter(position);
                        if (this.layerOptions.zoom == undefined)
                            this.layerOptions.zoom = 13;
                        this.map.setZoom(this.layerOptions.zoom);
                    }
                }
            }

            if (this.layerOptions.center) {

                var options = this.layerOptions.centerOptions;
                var centerPoint = options.point;
                var centerLatLng = options.latlng;
                if (centerLatLng == undefined) {
                    var detail = mapIcaoEntryNames[centerPoint];
                    if (detail == undefined)
                        return;
                    position = this.getLatLngMapObject(detail.Latitude, detail.Longitude);
                }
                else {
                    position = centerLatLng;
                }
                if (options.imageType != null && options.imageType != undefined) {
                    var marker = this.getMapMarker(position, null, null, 1001);
                    layerElements.push(marker);
                    var markerLabel = this.getMapLabel(centerPoint, position, "white", "black", -15, -50);
                    layerElements.push(markerLabel);
                }

                this.map.setCenter(position);
            }

            this.addMapElement(layerElements);
            layer[name] = layerElements;
            this.layers.push(layer);
        };

        UWAMap.prototype.setMapZoom = function (intLevel) {
            this.map.setZoom(intLevel)
        };

        UWAMap.prototype.getMapZoom = function () {
            return this.map.getZoom();
        };

        UWAMap.prototype.setMapCenter = function (latlog) {
            this.map.setCenter(latlog);
        };

        UWAMap.prototype.removeLayers = function (reset) {

            var elements = this.mapElements;
            for (var i = 0; i < elements.length; i++) {
                elements[i].setMap(null);
            };
            this.mapElements = [];
            this.layers = [];

            if (reset == true) {
                this.map.setCenter(this.mapOptions.center);
                this.map.setZoom(this.mapOptions.zoom);
            };

        };

        UWAMap.prototype.addNats = function (inputCollection) {

            var bounds = new google.maps.LatLngBounds();
            var txt, position, type = "waypoint", zindex = 10001, row = 0, length = inputCollection.length;
            for (row; row < length; row++) {
                var segment = [];
                var trackLetter = inputCollection[row].TrackLetter;
                var allWaypoints = inputCollection[row].WayPoints;
                for (var waypointIndex = 0; waypointIndex <= allWaypoints.length - 1; waypointIndex++) {
                    segment.push(this.getLatLngMapObject(allWaypoints[waypointIndex].Latitude, -allWaypoints[waypointIndex].Longitude));
                    bounds.extend(this.getLatLngMapObject(allWaypoints[waypointIndex].Latitude, -allWaypoints[waypointIndex].Longitude));
                }
                var nATsTrack = this.getMapRoute(true, "#0099FF", 1, 2, true, segment);
                this.natTrackElement.push(nATsTrack);
                var positionofLabel = this.getNATsMidPoint(segment);
                var nATLetter = this.getMapLabel(trackLetter, positionofLabel, "#0099FF", "#FFFFFF", 0, -8);
                this.natTrackElement.push(nATLetter);
                nATsTrack.setMap(this.map);
                nATLetter.open(this.map);
                var srtContent = inputCollection[row].Levels.join();;
                var infowindow = new google.maps.InfoWindow({
                    content: '<div>Levels: ' + srtContent + '</div>',
                    zIndex: 10000
                });
                google.maps.event.addListener(nATsTrack, 'click', (function (nATLetter, infowindow, row) {
                    return function () {
                        var location = nATLetter.getPosition();
                        infowindow.setPosition(location);
                        infowindow.open(this.map);
                    }
                })(nATLetter, infowindow, row));
                this.map.fitBounds(bounds);
            }

        }

        UWAMap.prototype.removeNats = function () {

            var i = 0;
            var elementLength = this.natTrackElement.length;

            for (i = 0; i < elementLength; i++) {
                this.natTrackElement[i].setMap(null);
            }

            this.map.setCenter(this.mapOptions.center);
            this.map.setZoom(this.mapOptions.zoom);
            this.natTrackElement = [];
        };

        UWAMap.prototype.removeLayer = function (layerName) {

            var mapLayers = this.layers;
            var layerCount = mapLayers.length;
            for (var i = 0; i < layerCount; i++) {
                var layer = mapLayers[i];
                if (layer != undefined) {
                    if (layer[layerName] != undefined) {
                        var layerElements = layer[layerName];
                        for (var j = 0; j < layerElements.length; j++) {
                            layerElements[j].setMap(null);
                        }
                        this.layers = jQuery.grep(mapLayers, function (n, index) {
                            return (index != i);
                        });
                    }
                }
            }
            if (this.layers.length <= 0) {
                this.map.setCenter(this.mapOptions.center);
                this.map.setZoom(this.mapOptions.zoom);
            }
        }

        UWAMap.prototype.addWeatherLayers = function (weaLayerName, options) {
            var cObj = this;
            
            var weaLayer;
            var weatherLayer = {};
            var tempWeaLayerOption = {};
            if (options == undefined)
                this.weatherLayerOptions = this.getWeatherLayerDefaultOptions();
            else
                this.weatherLayerOptions = options;



            if (this.weatherLayerOptions.type == "KML") {
                
                if (this.weatherLayerOptions.group == "tropical") {
                    weaLayer = new google.maps.KmlLayer({
                        url: 'http://weather.universalweather.net/api/storm/getstorm?stationId=' + cObj.weatherLayerOptions.stationId + '&stormId=' + cObj.weatherLayerOptions.stormId + '&fmt=kml',
                        preserveViewport: true
                    });

                    weaLayer.setMap(this.map);
                    weatherLayer[weaLayerName] = weaLayer;
                    this.weatherLayers.push(weatherLayer);
                }
                else {
                    for (var i = 0; i < cObj.weatherLayerOptions.product.length; i++) {
                        if (weaLayerName.indexOf("InternationalSigmet") != -1) {
                            weaLayer = new google.maps.KmlLayer({
                                url: 'http://weather.universalweather.net/api/gfs/internationalsigmets?hazardType=' + cObj.weatherLayerOptions.product[i] + '&fmt=kml',
                                preserveViewport: true
                            });
                        }

                        if (weaLayerName.indexOf("USSigmet") != -1) {
                                weaLayer = new google.maps.KmlLayer({
                                url: 'http://weather.universalweather.net/api/gfs/airsigmetsdb?airsigmetType=sigmet&hazardType=' + cObj.weatherLayerOptions.product[i] + '&fmt=kml',
                                preserveViewport: true
                            });

                        }

                        if (weaLayerName.indexOf("USAirmet") != -1) {
                            weaLayer = new google.maps.KmlLayer({
                                url: 'http://weather.universalweather.net/api/gfs/airsigmets?airmetType=' + cObj.weatherLayerOptions.product[i] + '&fmt=kml',
                                preserveViewport: true
                            });
                        }
                        
                        if (weaLayerName.indexOf("Weather Depiction") != -1) {
                            weaLayer = new google.maps.KmlLayer({
                                url: 'https://weather.universalweather.com/api/metar/getallmetars?fmt=kml',
                                preserveViewport: true
                            });
                        }

                        if (cObj.weatherLayerOptions.product == "wxdepiction_tile") {
                            google.maps.event.addListener(this.map, 'zoom_changed', function () {
                                if (mainMap.getZoom() >= 6) {
                                    weaLayer.setMap(mainMap);
                                } else {
                                    weaLayer.setMap(null);
                                }
                                var name = weaLayerName + uvMap.weatherLayerOptions.product;
                                weatherLayer[name] = weaLayer;
                                uvMap.weatherLayers.push(weatherLayer);
                            });

                            if(mainMap.getZoom() >= 6)
                            {
                                weaLayer.setMap(this.map);
                                var name = weaLayerName + cObj.weatherLayerOptions.product[i];
                                weatherLayer[name] = weaLayer;
                                this.weatherLayers.push(weatherLayer);
                            }
                        }
                        else {
                            weaLayer.setMap(this.map);
                            var name = weaLayerName + cObj.weatherLayerOptions.product[i];
                            weatherLayer[name] = weaLayer;
                            this.weatherLayers.push(weatherLayer);
                        }

                    }
                }
            }
            else {
                weaLayer = {
                    getTileUrl: function (coord, zoom) {

                        var y = coord.y;
                        var x = coord.x;
                        var tileRange = 1 << zoom;
                        if (y < 0 || y >= tileRange) {
                            return null;
                        }
                        if (x < 0 || x >= tileRange) {
                            x = (x % tileRange + tileRange) % tileRange;
                        }
                        ncoord = {
                            x: x,
                            y: y
                        };
                        if (!ncoord) {
                            return null;
                        }


                        return cObj.BuildTileURL(cObj.weatherLayerOptions.product, cObj.weatherLayerOptions.isGraphicServer, zoom, ncoord.x, ncoord.y, cObj.weatherLayerOptions.validTime, cObj.weatherLayerOptions.flightLevel);

                    },
                    tileSize: new google.maps.Size(256, 256),
                    maxZoom: 12,
                    minZoom: 2,
                    opacity: cObj.weatherLayerOptions.opacity,
                    name: weaLayerName
                };

                this.map.overlayMapTypes.setAt(this.weatherLayerOptions.layerNumber, new google.maps.ImageMapType(weaLayer));
                weatherLayer[weaLayerName] = weaLayer;
                this.weatherLayers.push(weatherLayer);
                tempWeaLayerOption[weaLayerName] = cObj.weatherLayerOptions;
                this.selectedWeatherLayersSettings.push(tempWeaLayerOption);

            }

        };

        UWAMap.prototype.removeWeatherLayers = function (weaLayerName, layerNumber, product, type, group) {
            var weaLayers = this.weatherLayers;
            var weaLayerCount = weaLayers.length;
            for (var i = 0; i < weaLayerCount; i++) {
                var layer = weaLayers[i];
                if (type == "KML") {

                    if (group == "tropical") {

                        if (layer[weaLayerName] != undefined) {
                            var getLayer = layer[weaLayerName];
                            getLayer.setMap(null);
                        }

                    } else {
                        for (var j = 0; j < product.length ; j++) {
                            var name = weaLayerName + product[j];
                            
                            if (layer[name] != undefined) {
                                var getLayer = layer[name];
                                console.log(getLayer)
                                getLayer.setMap(null);
                                this.weatherLayers = jQuery.grep(weaLayers, function (n, index) {
                                    return (index != i);
                                });
                            }
                        }
                    }
                }
                else {
                    if (layer[weaLayerName] != undefined) {
                        this.map.overlayMapTypes.setAt(layerNumber, null);

                        this.weatherLayers = jQuery.grep(weaLayers, function (n, index) {
                            return (index != i);
                        });
                    }
                }
            }
        };

        UWAMap.prototype.weatherMapVTLabel = function (txt) {
            this.map.controls[google.maps.ControlPosition.TOP_LEFT].clear();
            var weatherControlDiv = document.createElement('div');
            var weatherControl = new this.mapLabelControlDiv(weatherControlDiv, this.map, txt);
            weatherControlDiv.index = 1;
            this.map.controls[google.maps.ControlPosition.TOP_LEFT].push(weatherControlDiv);
        };

        UWAMap.prototype.removeMapVTLabel = function () {
            this.map.controls[google.maps.ControlPosition.TOP_LEFT].clear();
        };

        UWAMap.prototype.getWeatherLayerSetting = function (weaLayerName) {
            var allSettings = this.selectedWeatherLayersSettings;
            var arrLength = allSettings.length;
            var options = null;
            for (var i = 0; i < arrLength; i++) {
                var layerOptions = allSettings[i];
                if (layerOptions[weaLayerName] != undefined) {
                    options = layerOptions[weaLayerName];
                    break;
                }
            }
            return options;
        };

        UWAMap.prototype.removeWeatherLayerSetting = function (weaLayerName) {
            var layersOptions = this.selectedWeatherLayersSettings;

            for (var i = 0; i < layersOptions.length; i++) {
                var layerOptions = layersOptions[i];

                if (layerOptions[weaLayerName] != undefined) {
                    this.selectedWeatherLayersSettings = jQuery.grep(layersOptions, function (n, index) {
                        return (index != i);
                    });
                    break;
                }
            }
        }

        UWAMap.prototype.searchGroudService = function (request) {
            var obj = this;
            var arrRestaurant = [];
            var restaurantDetails = [];
            var infowindow = new google.maps.InfoWindow();
            this.bounds = new google.maps.LatLngBounds();
            var service = new google.maps.places.PlacesService(this.map);
            var results;
          
            if (request != undefined) {
                service.nearbySearch(request, function (results, status) {
                    if (status == google.maps.places.PlacesServiceStatus.OK) {
                        results.forEach(function (place) {
                            var iconImage = {
                                url: place.icon,
                                size: new google.maps.Size(71, 71),
                                origin: new google.maps.Point(0, 0),
                                anchor: new google.maps.Point(17, 34),
                                scaledSize: new google.maps.Size(25, 25)
                            };
                            var restaurant = new google.maps.Marker({
                                icon: iconImage, position: place.geometry.location
                            });
                            google.maps.event.addListener(restaurant, 'click', (function (place, restaurant) {
                                return function () {
                                    service.getDetails(place, function (result, status) {
                                        if (status !== google.maps.places.PlacesServiceStatus.OK) {
                                            console.error(status);
                                            return;
                                        }
                                        infowindow.setContent('<span style="padding: 0px; text-align:left" align="left"><h5>' + result.name
                                     + '</h5><p><b>Address: </b>' + result.formatted_address + '<br /><b>Phone Number: </b>' + result.formatted_phone_number + '<br />' +
                                     '<b>Website: </b><a  target="_blank" href=' + result.website + '>' + result.website + '</a></p>');
                                        infowindow.open(obj.map, restaurant);
                                    });
                                }
                            })(place, restaurant));
                            arrRestaurant.push(restaurant);
                            obj.bounds.extend(place.geometry.location);
                        });

                        obj.addMapElement(arrRestaurant);
                        obj.map.fitBounds(obj.bounds);
                    }
                });
            } else {
                results = obj.restaurantSearchBox.getPlaces();
                if (results == undefined || results.length == 0)
                    return;

                results.forEach(function (place) {
                    var iconImage = {
                        url: place.icon,
                        size: new google.maps.Size(71, 71),
                        origin: new google.maps.Point(0, 0),
                        anchor: new google.maps.Point(17, 34),
                        scaledSize: new google.maps.Size(25, 25)
                    };
                    var restaurant = new google.maps.Marker({
                        icon: iconImage, position: place.geometry.location
                    });
                    google.maps.event.addListener(restaurant, 'click', (function (place, restaurant) {
                        return function () {
                            service.getDetails(place, function (result, status) {
                                if (status !== google.maps.places.PlacesServiceStatus.OK) {
                                    console.error(status);
                                    return;
                                }
                                infowindow.setContent('<span style="padding: 0px; text-align:left" align="left"><h5>' + result.name
                             + '</h5><p><b>Address: </b>' + result.formatted_address + '<br /><b>Phone Number: </b>' + result.formatted_phone_number + '<br />' +
                             '<b>Website: </b><a  target="_blank" href=' + result.website + '>' + result.website + '</a></p>');
                                infowindow.open(obj.map, restaurant);
                            });
                        }
                    })(place, restaurant));

                    arrRestaurant.push(restaurant);
                    if (place.geometry.viewport) {
                        // Only geocodes have viewport.
                        obj.bounds.union(place.geometry.viewport);
                    } else {
                        obj.bounds.extend(place.geometry.location);
                    }

                });
                obj.addMapElement(arrRestaurant);
                obj.map.fitBounds(obj.bounds);
            }
        };

        UWAMap.prototype.initializeRestaurantSearchBox = function () {
            var obj = this;
            obj.restaurantSearchBox = new google.maps.places.SearchBox((document.getElementById('txtSearchRestaurants')));

            obj.map.addListener('bounds_changed', function () {
                if (obj.restaurantSearchBox != undefined)
                    obj.restaurantSearchBox.setBounds(obj.map.getBounds());
            });
        };

        UWAMap.prototype.getSearchPlace = function () {
            return this.restaurantSearchBox.getPlaces()[0].geometry.location;
        };

        UWAMap.prototype.clearRestaurantsSearch = function () {

            this.removeMapElement(this.mapElements)
        };

        UWAMap.prototype.updateMapType = function (mapType) {
           
            switch (mapType) {
                case "SATELLITE" :
                    this.map.setMapTypeId(google.maps.MapTypeId.SATELLITE);
                break;
                case "ROADMAP" :
                   this.map.setMapTypeId(google.maps.MapTypeId.ROADMAP);
                break;
                case "HYBRID" :
                    this.map.setMapTypeId(google.maps.MapTypeId.HYBRID);
                break;
                case "TERRAIN" :
                    this.map.setMapTypeId(google.maps.MapTypeId.TERRAIN);
                break;
                               
            };
             
        };  