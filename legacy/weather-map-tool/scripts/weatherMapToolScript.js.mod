

function MapMenu(div, settingDialog) {
    var thisMenu = this;
    thisMenu.divElem = div;
    thisMenu.validTimes = [];
    thisMenu.selectedValidTime = null;
    thisMenu.flightLevel = 390;
    

    var outerDiv = document.createElement("div");
    outerDiv.innerHTML = "Menu";
    outerDiv.style.backgroundColor = "#fff";
    outerDiv.style.border = "2px solid #666";
    outerDiv.style.padding = "2px";
    outerDiv.style.textAlign = "center";

    div.appendChild(outerDiv);

    var listDiv = document.createElement("div");
    outerDiv.appendChild(listDiv);

    thisMenu.listDiv = listDiv;
    thisMenu.items = [];
    thisMenu.settingDialog = settingDialog;

    thisMenu.addItem = function (item, callback, parentEl) {
        parentEl = parentEl || thisMenu.listDiv;
        thisMenu.items.push({ "text": item.text, "value": item.value });

        var itemDiv = document.createElement("div");
        itemDiv.style.textAlign = "left";
        itemDiv.style.padding = "1px 2px 2px 0px";

        var control;
        var textSpan;

        if (item.type === "check") {
            control = document.createElement("input");
            control.type = "checkbox";
            control.checked = item.checked;
            control.style.padding = "0px";
            control.style.margin = "0px 2px 0 0";
            control.style.verticalAlign = "middle";
            control.onclick = function () {
                callback(item.value, control.checked);
            }
            control.setAttribute("data-value", item.value);
            if (typeof item.product !== "undefined") {
                if (item.product instanceof Array) {
                    control.setAttribute("data-prodname", "," + item.product.join());
                } else {
                    control.setAttribute("data-prodname", item.product);
                }
            }
            control.setAttribute("data-name", item.layerName);
            control.setAttribute("data-layerType", item.layerType);
            control.setAttribute("data-usesVT", (item.setting && item.setting.validTime && item.setting.validTime === true));       /* if the item will display validTime in settings dialog box, then it should use validTime. */
            control.setAttribute("data-usesFL", (item.setting && item.setting.flightLevel && item.setting.flightLevel === true));     /* if the item will display flightLevel in settings dialog box, then it should use flightLevel.  There are items where it should be explicit to not use flightLevels */
            control.setAttribute("data-graphic", item.isGraphic);
            
                
            if (item.stationId) {
                control.setAttribute("data-stationId", item.stationId);
            }
            if (item.id) {
                control.setAttribute("data-id", item.id);
            }
            itemDiv.appendChild(control);
            textSpan = document.createElement("span");
            textSpan.innerHTML = item.text;
            itemDiv.appendChild(textSpan);
            
            if (item.setting) {
                var spanSettingCheckbox = document.createElement("span");
                spanSettingCheckbox.className = "setting-icon clickable icon-middle pull-right";
                spanSettingCheckbox.onclick = function () {
                    thisMenu.showSettingDialog(item.value, item.setting.opacity, item.setting.flightLevel, item.setting.validTime);
                };
                itemDiv.appendChild(spanSettingCheckbox);
            }
            parentEl.appendChild(itemDiv);
        }
        else if (item.type === "radio") {
            control = document.createElement("input");
            control.type = "radio";
            control.name = item.radiogroup;
            control.checked = item.checked;
            control.style.padding = "0px";
            control.style.margin = "0px 2px 0 0";
            control.style.verticalAlign = "middle";
            control.onclick = function () {
                callback(item.value, control.checked);
            }
            control.setAttribute("data-value", item.value);
            if (typeof item.product !== "undefined") {
                if (item.product instanceof Array) {
                    control.setAttribute("data-prodname", item.product.join());
                } else {
                    control.setAttribute("data-prodname", item.product);
                }
            }
            control.setAttribute("data-group", item.radiogroup);
            control.setAttribute("data-name", item.layerName);
            control.setAttribute("data-layerType", item.layerType);
            control.setAttribute("data-usesVT", (item.setting && item.setting.validTime && item.setting.validTime === true));       /* if the item will display validTime in settings dialog box, then it should use validTime. */
            control.setAttribute("data-usesFL", (item.setting && item.setting.flightLevel && item.setting.flightLevel === true));     /* if the item will display flightLevel in settings dialog box, then it should use flightLevel.  There are items where it should be explicit to not use flightLevels */
            control.setAttribute("data-graphic", item.isGraphic);

            if (item.stationId) {
                control.setAttribute("data-stationId", item.stationId);
            }
            if (item.id) {
                control.setAttribute("data-id", item.id);
            }
            itemDiv.appendChild(control);
            textSpan = document.createElement("span");
            textSpan.innerHTML = item.text;
            itemDiv.appendChild(textSpan);
            if (item.setting) {
                var spanSettingRadio = document.createElement("div");
                spanSettingRadio.className = "setting-icon clickable icon-middle pull-right";
                spanSettingRadio.onclick = function() {
                    thisMenu.showSettingDialog(item.value, item.setting.opacity, item.setting.flightLevel, item.setting.validTime);
                };
                itemDiv.appendChild(spanSettingRadio);
            }
            parentEl.appendChild(itemDiv);
        }
        else if (item.type === "group") {
            control = this.addCollapsableGroup(item, callback);
            itemDiv.appendChild(control);
            parentEl.appendChild(itemDiv);

        }

    };

    thisMenu.addCollapsableGroup = function (item, callback) {
        var that = this;
        var ul = document.createElement("ul");
        ul.className = "list-unstyled panel-group";

        var li = document.createElement("li");
        li.className = "panel";


        var a = document.createElement("a");
        a.className = "clickable collapsed";
        a.setAttribute("data-toggle", "collapse");
        a.setAttribute("data-target", "#subitems" + item.value);
        a.style.cursor = "pointer";

        var span = document.createElement("span");
        span.className = "glyphicon glyphicon-folder-close";
        a.appendChild(span);

        var textNode = document.createTextNode(item.text);
        a.appendChild(textNode);

        li.appendChild(a);

        ul.appendChild(li);

        if (item.items !== undefined && item.items !== null && item.items.length > 0) {
            var ulChildren = document.createElement("ul");
            ulChildren.setAttribute("id", "subitems" + item.value);
            ulChildren.className = "collapse list-unstyled";
            li.appendChild(ulChildren);

            var itemDom;
            for (var i = 0; i < item.items.length; i++) {
                var subItem = item.items[i];
                itemDom = document.createElement("li");
                ulChildren.appendChild(itemDom);
                that.addItem(subItem, callback, itemDom);
            }
        }

        return ul;
    };

    thisMenu.addGroup = function () {
        this.addDivider();

        var groupDiv = document.createElement("div");
        thisMenu.listDiv.appendChild(groupDiv);

        return groupDiv;

    };

    thisMenu.addDivider = function () {
        var divider = document.createElement("div");
        var hr = document.createElement("hr");
        hr.style.marginTop = "3px";
        hr.style.marginBottom = "3px";
        divider.appendChild(hr);

        thisMenu.listDiv.appendChild(divider);
    };

    thisMenu.showSettingDialog = function (id, showOpacity, showFlight, showValidTimes) {
        $("#layerSetting").html("");
        $("#layerSetting").append('<input type="hidden" id="checkboxId"/>');
        var opacityDiv = $('<div class="form-group pad5px clearfix setting-opacity">');
        $("#layerSetting").append(opacityDiv);
        $(opacityDiv).append('<label class="col-md-3 control-label">Opacity</label>');
        var opacityDiv2 = $('<div class="col-md-9">');
        $(opacityDiv).append(opacityDiv2);
        var opacityDDL = $('<select class="form-control" id="ddlOpacity">');
        $(opacityDiv2).append(opacityDDL);
        for (var i = 1; i <= 100; i++) {
            opacityDDL.append('<option>' + i + '</option>');
        }

        $("#layerSetting").append('<div class="has-border bottom setting-flightLevel"></div>');
        var flightLevelDiv = $('<div class="clearfix setting-flightLevel">');
        $("#layerSetting").append(flightLevelDiv);
        $(flightLevelDiv).append('<p class="slide-label pull-left"><label class="col-md-3 control-label">Flight Level</label></p><input type="text" id="txtFlightLevel" value="390"/>');

        $("#layerSetting").append('<div class="has-border bottom setting-validTime"></div>');
        var validTimeDiv = $('<div class="form-group pad5px clearfix setting-validTime">');
        $("#layerSetting").append(validTimeDiv);
        $(validTimeDiv).append('<label class="col-md-3 control-label">Valid Time</label>');
        var validTimeDiv2 = $('<div class="col-md-9">');
        $(validTimeDiv).append(validTimeDiv2);
        $(validTimeDiv2).append('<select class="form-control" id="ddlWeatherValidTime"></select>');

        $("#checkboxId").val(id);
        $("#" + thisMenu.settingDialog + " .setting-opacity").css("visibility", (showOpacity === true ? "visible" : "hidden"));
        $("#" + thisMenu.settingDialog + " .setting-flightLevel").css("visibility", (showFlight === true ? "visible" : "hidden"));
        $("#" + thisMenu.settingDialog + " .setting-validTime").css("visibility", (showValidTimes === true ? "visible" : "hidden"));

        $("#ddlWeatherValidTime").empty();
        if (typeof (thisMenu.validTimes) !== "undefined" && thisMenu.validTimes.length > 0) {
            $.each(thisMenu.validTimes, function (index, value) {
                if (value == thisMenu.selectedValidTime) {
                    $("#ddlWeatherValidTime").append("<option selected>" + value + "</option>");
                } else {
                    $("#ddlWeatherValidTime").append("<option>" + value + "</option>");
                }

            });
        }
        $('#' + thisMenu.settingDialog).dialog("open");
    }

    

    thisMenu._initializeEventHandlers = function () {
        $(thisMenu.divElem).find("[data-target]").on("click", function () {
            $($(this).attr("data-target")).toggle();
        });
    }
};









/*
 * parameter: options
 * 		disableDefaultUI (default = true)
 * 		mapTypeId (default = google.maps.MapTypeId.ROADMAP)
 *		includeMapTypeControl (custom, default = false)
 *		items (object with the following properties: text, value, lat, lng)
 *		menuDiv = DOM element of menu div 
 */
function SimpleMap(options) {
    var thisMap = this;
    thisMap.elemid = "";
    options = options || {};
    
    //manage the options
    if (!options.disableDefaultUI) {
        options.disableDefaultUI = true;
    }
    if (!options.mapTypeId) {
        options.mapTypeId = google.maps.MapTypeId.ROADMAP;
    }
    if (options.includeMapTypeControl) {
        options.mapTypeControl = true;
        options.mapTypeControlOptions = {
            style: google.maps.MapTypeControlStyle.DROPDOWN_MENU,
            mapTypeIds: [
                google.maps.MapTypeId.ROADMAP,
                google.maps.MapTypeId.TERRAIN,
                google.maps.MapTypeId.SATELLITE,
                google.maps.MapTypeId.HYBRID
            ]
        };
    }
    if (options.menuDiv) {
        thisMap.menuDiv = options.menuDiv;
    }
    thisMap.menuGroups = options.menuGroups || [];
    thisMap.options = options;
    thisMap.mapObject = {};
    thisMap.markers = [];
    thisMap.layerIdsToReAttach = [];
    thisMap.weathersDisplayed = [];     //array of weatherInfo's (see _pushWeatherInfo())


    thisMap.attachToElem = function(id) {
        thisMap.elemid = id;
        //that.mapObject = new google.maps.Map(document.getElementById(that.elemid), that.options);
        thisMap.mapObject = new UWAMap(thisMap.elemid);
        thisMap.mapObject.initializeMap();

        if (thisMap.menuGroups !== undefined && thisMap.menuGroups !== null && thisMap.menuGroups.length > 0) {

            thisMap.mapMenu = new MapMenu(thisMap.menuDiv, options.settingDialog);

            for (var i = 0; i < thisMap.menuGroups.length; i++) {
                var group = thisMap.menuGroups[i];


                thisMap.mapMenu.addGroup();
                for (var j = 0; j < group.length; j++) {
                    var item = group[j];

                    var callback = function(value, checked) {
                        thisMap._controlEventHandler(value, checked);
                    };
                    thisMap.mapMenu.addItem(item, callback);

                    if (item.lat && item.lng) {
                        var marker = new google.maps.Marker({
                            position: { lat: item.lat, lng: item.lng },
                            map: thisMap.mapObject,
                            title: item.text
                        });
                        marker.setVisible(true);
                        thisMap.markers.push(marker);
                    }
                }

            }
            thisMap.mapMenu._initializeEventHandlers();
        }
    };


    thisMap.removeGroupLayers = function (groupname) {
        $("[data-group=" + groupname + "]").each(function(index, element) {
            var id = $(element).attr("data-value");
            //var layerName = $(element).attr("data-name");
            //var prod = $(element).attr("data-prodname");
            //thisMap.mapObject.removeWeatherLayers(layerName, id, prod);
            thisMap._removeWeatherInfo(id);
        });
        
    };

    // setting = { opacity, validTime, flightLevel } (all are optional)
    thisMap.updateLayerOptions = function(id, setting) {
        thisMap._updateSettings(setting);
    };

    
    thisMap._updateSettings = function (setting) {
        console.log("xxx _updateSettings: setting.opacity = " + setting.opacity + "; setting.validTime = " + setting.validTime);
        if (typeof setting === "undefined" || setting === null) {
            return;
        }
        if (typeof setting.flightLevel !== "undefined" && setting.flightLevel !== null) {
            thisMap.mapMenu.flightLevel = setting.flightLevel;
        }
        if (typeof setting.validTime !== "undefined" && setting.validTime !== null) {
            thisMap.mapMenu.selectedValidTime = setting.validTime;
        }

        thisMap.layerIdsToReAttach = [];
        
        for (var i = thisMap.weathersDisplayed.length - 1; i >= 0; i--) {
            var weatherLayer = thisMap.weathersDisplayed[i];
            var id = weatherLayer.id;
            //var layerName = weatherLayer.layerName;
            //var prod = weatherLayer.product;
            //var layerType = weatherLayer.layerType ? weatherLayer.layerType.toUpperCase() : null;
            //var groupName = weatherLayer.groupName ? weatherLayer.groupName : null;
            
            //thisMap.mapObject.removeWeatherLayers(layerName, id, prod, layerType, groupName);
            thisMap.layerIdsToReAttach.push(parseInt(id));
        }

        for (var j = thisMap.layerIdsToReAttach.length - 1; j >= 0 ; j--) {
            thisMap._removeWeatherInfo(thisMap.layerIdsToReAttach[j]);
        }

        thisMap._reAttachLayers();
    };

    // weatherInfo = { layerName: "", id: "", prod: "", layerType: "", groupName: "" }
    // e.g. { layerName: "mylayer", id: 711, prod: "mylayer_tile", layerType: "kml", groupName: "" }
    // the last two options could be absent for non-kml layers
    thisMap._pushWeatherInfo = function(weatherInfo) {
        thisMap.weathersDisplayed.push(weatherInfo);
    };

    thisMap._removeWeatherInfo = function (id) {
        var weatherInfo;
        var isMatched = false;
        for (var i = 0; i < thisMap.weathersDisplayed.length; i++) {
            weatherInfo = thisMap.weathersDisplayed[i];
            if (weatherInfo.id == id) {
                isMatched = true;
                thisMap.weathersDisplayed.splice(i, 1);
                break;
            }
        }
        if (isMatched) {
            thisMap.mapObject.removeWeatherLayers(weatherInfo.layerName, weatherInfo.id, weatherInfo.prod, weatherInfo.layerType ? weatherInfo.layerType.toUpperCase() : null, weatherInfo.groupName ? weatherInfo.groupName : null);
        }
    }

    thisMap._reAttachLayers = function() {
        if (typeof thisMap.layerIdsToReAttach === "undefined" || thisMap.layerIdsToReAttach === null || thisMap.layerIdsToReAttach.length < 1) {
            return;
        }

        var id = thisMap.layerIdsToReAttach[thisMap.layerIdsToReAttach.length - 1];
        thisMap.layerIdsToReAttach.pop();
        thisMap._controlEventHandler(id, true);

        setTimeout(thisMap._reAttachLayers, 1);
    };

    thisMap._controlEventHandler = function (id, value) {
        console.log("_controlEventHandler: id = " + id + ", value = " + value + ", FL = " + thisMap.mapMenu.flightLevel + ", VT = " + thisMap.mapMenu.selectedValidTime);

        var node = $("[data-value=" + id + "]");

        var product = thisMap._extractProductName(node);

        var isGraphic = node.attr("data-graphic");
        var needsValidTimeQuery = node.attr("data-usesVT");
        var layerName = node.attr("data-name");

        var flightLevel = null;
        var flTemp = node.attr("data-usesFL");
        if (typeof flTemp !== "undefined" && flTemp !== null && flTemp === true) {
            flightLevel = thisMap.mapMenu.flightLevel;
        }
        
        var layerType = node.attr("data-layerType");
        var isKML = (typeof layerType !== "undefined" && layerType !== null && layerType.toLowerCase() === "kml");
        var groupName = "";
        var stationId = null, stormId = null;
        var opacityValue = 100;

        groupName = node.attr("data-group");
        if (typeof groupName !== "undefined" && groupName !== null && groupName.length > 0) {
            thisMap.removeGroupLayers(groupName);
        }

        if (node !== null && typeof product !== "undefined") {
            if (value === true) {
                //if (setting && setting.flightLevel) {
                //    flightLevel = setting.flightLevel;
                //}
                //if (setting && setting.opacity) {
                //    opacityValue = setting.opacity;
                //}
                

                if (!isKML) {
                    if (needsValidTimeQuery == "true") {
                        if (typeof (thisMap.mapMenu.validTimes) === "undefined" || thisMap.mapMenu.validTimes === null || thisMap.mapMenu.validTimes.length < 1) {
                            var yql_url = "https://query.yahooapis.com/v1/public/yql";
                          //var url = "http://wxtiles.universalweather.com/api/tile/getvalidtimes?product=" + product + "&bogus=16:00&ext=.json";
                            var url = "file:///Users/weihuang/gm/images/getvalidtimes?product=" + product + "&bogus=16:00&ext=.json";
                            $.ajax({
                                url: yql_url,
                                data: {
                                    q: "SELECT * FROM json WHERE url = '" + url + "'",
                                    format: "json",
                                    jsonCompat: "new"
                                },
                                dataType: "jsonp",
                                error: function(jqXHR, textStatus, errorThrown) {
                                    console.log("error! " + textStatus + ", " + errorThrown);
                                },
                                success: function(data) {
                                    if (data && data.query && data.query.results && data.query.results.json && data.query.results.json.key_values && data.query.results.json.key_values.length > 0) {
                                        thisMap.mapMenu.validTimes = data.query.results.json.key_values;
                                        thisMap.mapMenu.selectedValidTime = thisMap.mapMenu.validTimes[0];
                                        var validTimeValue = thisMap.mapMenu.selectedValidTime;
                                        thisMap.mapObject.addWeatherLayers(layerName, { flightLevel: flightLevel, isGraphicServer: isGraphic, layerNumber: id, opacity: opacityValue, product: product, validTime: validTimeValue, group: groupName });
                                        thisMap._pushWeatherInfo({ layerName: layerName, id: id, product: product, groupName: groupName });
                                        //if (thisMap.layerIdsToReAttach.length > 0) {
                                        //    thisMap._reAttachLayers();
                                        //}
                                    }
                                }
                            });
                
                            
                        } else {
                            var validTimeValue = thisMap.mapMenu.selectedValidTime;
                            thisMap.mapObject.addWeatherLayers(layerName, { flightLevel: flightLevel, isGraphicServer: isGraphic, layerNumber: id, opacity: opacityValue, product: product, validTime: validTimeValue, group: groupName });
                            thisMap._pushWeatherInfo({ layerName: layerName, id: id, product: product, groupName: groupName });
                            //if (thisMap.layerIdsToReAttach.length > 0) {
                            //    thisMap._reAttachLayers();
                            //}
                        }
                        
                    } else {
                        thisMap.mapObject.addWeatherLayers(layerName, { flightLevel: flightLevel, isGraphicServer: isGraphic, layerNumber: id, opacity: opacityValue, product: product, validTime: null, group: groupName });
                        thisMap._pushWeatherInfo({ layerName: layerName, id: id, product: product, groupName: groupName });
                        //if (thisMap.layerIdsToReAttach.length > 0) {
                        //    thisMap._reAttachLayers();
                        //}
                    }
                } else {
                    thisMap.mapObject.addWeatherLayers(layerName, { product: product, type: "KML", group: groupName, stationId: stationId, stormId: stormId });
                    thisMap._pushWeatherInfo({ layerName: layerName, id: id, product: product, groupName: groupName, layerType: "kml" });
                    //if (thisMap.layerIdsToReAttach.length > 0) {
                    //    thisMap._reAttachLayers();
                    //}
                }
                
                
            } else {
                thisMap._removeWeatherInfo(id);
                //if (!isKML) {
                //    thisMap.mapObject.removeWeatherLayers(layerName, id, product);
                //} else {
                //    thisMap.mapObject.removeWeatherLayers(layerName, id, product, "KML", groupName);
                //}
            }
        }
    }

    thisMap._extractProductName = function(node) {
        var product = $(node).attr("data-prodname");
        if (typeof product !== "undefined" && product !== null) {
            if (product.indexOf(",") >= 0) {
                if (product.indexOf(",") === 0) {
                    product = product.split(",").slice(1);
                } else {
                    product = product.split(",");
                }
            }
        }
        return product;
    }

    /*
     * values: 	google.maps.MapTypeId.ROADMAP
     *			google.maps.MapTypeId.SATELLITE
     *			google.maps.MapTypeId.HYBRID
     *			google.maps.MapTypeId.TERRAIN
     */
    thisMap.setMapType = function (mapTypeId) {
        thisMap.mapObject.setMapTypeId(mapTypeId);
    }
}















