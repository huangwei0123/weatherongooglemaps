
uvMap = {};
uvMapSlider = {};

var animArray = [],
    radioArray = [],
    prevId;
var tArray = [];
var selectedLyrs = []
var tropicalStorms = [];
//Edited by: Wachira - 20160728
var mapCanvas;

function UWAMenu() {
    this.menuType = "vertical";//this.getParameters("menuType");; // horizontal || vertical
  this.prevRadioId;   
};

UWAMenu.prototype.initMap = function () {

    //Edited by: Lakmal - 20160722
    // Set the vibility and load the map based on the menu type
    if (this.menuType == "horizontal") {
        uvMap = new UWAMap("map_canvas");
        $("#vert_OuterDiv").hide();
        $("#map_canvas_v").hide();
        mapCanvas = 'map_canvas'; //Edited by: Wachira - 20160728
    }
    else {
        uvMap = new UWAMap("map_canvas_v");
        $("#map_canvas").hide();
        $("#outerDiv").hide();
        $("#flight_outer_div").hide();
        mapCanvas = 'map_canvas_v'; //Edited by: Wachira - 20160728
    }

  uvMap.initializeMap()
  uvMapSlider = new UWATimeline();
  uvMapSlider.addTimeline();
  this.addMenu();
 
};


UWAMenu.prototype.addBaseMenu = function() {
    _this = this;

  $("#outerDiv").append("<div id='menu_div'></div>");

  $("#menu_div").append("<ul id='main-menu' class='sm sm-blue sm-horizontal collapsed'>");
   
  for (var i = 0; i < groups.length; i++) {
    sName = groups[i].sName;
    grpName = groups[i].grpName;

    $("#main-menu").append("<li data-group =" + sName + " ><a href='#'><span>" + grpName + "</span></a></li>");
 
    this.addSubMenus(groups[i], sName, $(["data-group=" + sName]));
  }
  
  // Adding flight menu items
  $("#wrapper").append("<ul id='tabs'></div>");

  for (var i = 0; i < flights.length; i++) {
      sName = flights[i].sName;
      grpName = flights[i].grpName;

      $("#tabs li").removeClass("current");


      $("#tabs").append("<li class='current' data-group =" + sName + " ><a class='tab' id='" +
            sName + "' href='#'>" + grpName +
            "</a><a href='#' class='remove'></a></li>");

      node = $("[id=" + sName + "]");

      node.on('click', function () {
          _this.loadAddTripForm();
      }).bind(this);


      //}
      this.addFlightSubMenus(flights[i], sName, $(["data-group=" + sName]));
  }
  //$("#wrapper").append('<button class="AddUser">Add User</button>');
  //$("#wrapper").append('<div id="AddUserForm"></div>');
   
};

UWAMenu.prototype.addMenu = function () {

    if (this.menuType == 'horizontal') {
      uvMapSlider.addBaseMenu();
    }
    else if (this.menuType == 'vertical') {
      this.addBaseVertMenu();
    }
};

UWAMenu.prototype.addBaseVertMenu = function () {
    //$('body').append("<div id='vert_OuterDiv'></div>")
    $("#vert_OuterDiv").append("<div id='menu_div_v'></div>");// outer container
    $("#menu_div_v").append("<ul id='main-menu-v'></ul>");

    for (var i = 0; i < groups.length; i++) {
        sName = groups[i].sName;
        grpName = groups[i].grpName;

        if (groups[i].single && groups[i].single == true) {
            for (var k = 0; k < groups[i].items.length; k++) {
                items = groups[i].items[k]
                prodName = items.product;
                layerName = items.layerName;
                value = items.value;
                type = items.type;

                $("#main-menu-v").append("<li class='layer-group list-unstyled' data-id=" + value + "><a href='#'></a></li>");
                var liSubMenu = $("li[data-id='" + value + "'] a");

                this.subMenuType(liSubMenu, type, value, items, sName);
            }

        }

        else {

            $("#main-menu-v").append("<li class='layer-group' data-group =" + sName + " ></li>");

            var li = $("li[data-group='" + sName + "']")
            li.append("<a href='#' class='clickable' data-toggle='collapse' data-target='#" + sName +
                      "' aria-expanded='false'><span class='icon-place'></span>" + grpName + "</a>")

            this.addSubMenus(groups[i], sName);
        }
    }

};


UWAMenu.prototype.addSubMenus = function (subMenu, grpSName) {

    if (subMenu.sName == grpSName) {
  
        if (subMenu.sName == 'tropical_cyclones')
        {
            var yql_url = params.yqlUrl;

            var wxHost = this.getParameters("wxHost");
            
            var url = wxHost + "/api/Storm/ActiveStorms?fmt=json";

            $.ajax({
                url: yql_url,
                data: {
                    q: "SELECT * FROM json WHERE url = '" + url + "'",
                    format: "json",
                    jsonCompat: "new"
                },
                dataType: "jsonp",
                error: function (jqXHR, textStatus, errorThrown) {
                    console.log("error! " + textStatus + ", " + errorThrown);
                },
                success: function (data) {
                    var cyclonesNode = [];

                    if (data && data.query && data.query.results && data.query.results.json && data.query.results.json.json && data.query.results.json.json.length > 0) {
                        var items = [];
                        for (var i = 0; i < data.query.results.json.json.length ; i++) {
                            var jsonItem = data.query.results.json.json[i];
                            var item = { 'layerName': jsonItem.Name, 'value': (41 + i), 'type': "check", 'checked': false, 'layerNameFull': jsonItem.StationId, 'layerType': "kml", 'needsVT': false, 'isGraphic': false, 'product': "tropical"};
                            
                            items.push(item);

                        }

                        cyclonesNode = items;
                    }

                    tropicalStorms = cyclonesNode;

                    for (var i = 0; i < tropicalStorms.length; i++) {

                        if (i == 0) {
                            li = $("[data-group=" + subMenu.sName + "]");
                            li.append("<ul id =" + subMenu.sName + " aria-expanded='false' class='collapse' style='height: 0px;'></ul>");
                        }
                        item = tropicalStorms;
                        ul = $("[id =" + subMenu.sName + "]");
                        ul.append("<li data-id=" + item[i].value + "><a href='#'></a></li>")
                        liSubMenu = $("[data-id =" + item[i].value + "] a");

                        uwaMenu.subMenuType(liSubMenu, item[i].type, item[i].value, item[i], subMenu.sName);

                    }

                    $('#main-menu').smartmenus();
                }
            });
            
        }
        else {
            for (var i = 0; i < subMenu.items.length; i++) {
      
                if (i == 0) {
                    li = $("[data-group=" + subMenu.sName + "]");
                    //Edited by Wachira: 20160729
                    li.append("<ul id =" + subMenu.sName +" aria-expanded='false' class='collapse list-unstyled' style='height: 0px; padding:3px;'></ul>");
                }
                item =subMenu.items;
                ul = $("[id =" +  subMenu.sName + "]");
                ul.append("<li data-id=" + item[i].value + "><a href='#'></a></li>")
                liSubMenu = $("[data-id =" + item[i].value + "] a");
       
                this.subMenuType(liSubMenu,  item[i].type, item[i].value, item[i],subMenu.sName);
   
            }
        }
  }
};

UWAMenu.prototype.addFlightSubMenus = function (subMenu, grpSName) {

    if (subMenu.sName == grpSName) {

        for (var i = 0; i < subMenu.items.length; i++) {

            if (i == 0) {
                li = $("[data-group=" + subMenu.sName + "]");
                li.append("<ul id =" + subMenu.sName + "></ul>");
            }
            item = subMenu.items;
            ul = $("[id =" + subMenu.sName + "]");
            ul.append("<li data-id=" + item[i].value + "><a href='#'></a></li>")
            liSubMenu = $("[data-id =" + item[i].value + "] a");

            this.subMenuType(liSubMenu, item[i].type, item[i].value, item[i]);

        }
    }

};

UWAMenu.prototype.subMenuType = function (subMenu, type, value, item,sName) {
  _this = this;
  
  if (type == "check") {
    
    subMenu.append("<label><input type='checkbox'; id= "+ value +">"+ "  " + item.layerName +"</label>");
  
    node = $('#' + value);
    node.attr("data-value", value);
    node.attr("data-needsVT", item.needsVT);
    node.attr("data-name", item.layerNameFull);
    node.attr("data-layerType", item.layerType);
    node.attr("checked", item.checked);
    node.attr("data-graphic", item.isGraphic);
    node.attr("data-grpname", sName);

    if (item.setting !== undefined ) {
      if (item.setting.validTime !== undefined) {
        node.attr("data-usesVT", item.setting.validTime);
      } 

      if (item.setting.flightLevel !== undefined) {
        node.attr("data-usesFL", item.setting.flightLevel);
      } 
     
    }

    if (item.product !== undefined) {
      if (!$.isArray(item.product)) {
        node.attr("data-product", item.product);
        product = item.product;
      } else {
        node.attr("data-product", "," + item.product.join());
        product = item.product.join();
      }
    }
    
    node.on('click', function () { //click event & callback
      _this._controlEventHandler(this.id, "check", sName);
    }).bind(this);

  } //End checkbox if

  if (type == "radio") {
      subMenu.append("<label><input type='radio'; id= " + value + ">" + "  " + item.layerName + "</label>");

    node = $('#' + value);
    node.attr("data-value", value);
    node.attr("name", item.radiogroup);
    node.attr("data-name", item.layerNameFull);
    node.attr("checked", item.checked);
    node.attr("data-grpname", sName);
   
    if (item.mapType !== undefined) { // google base map attribute
      node.attr("mapType", item.mapType);
    }
      
    if (item.product !== undefined) {
      if (!$.isArray(item.product)) {
        node.attr("data-product", item.product);
      } else {
       node.attr("data-product",  item.product.join());
      }
    }

    if (item.product !== undefined) {
      node.addClass("prevRadio");
    }

    var parent = node.closest('li')[0].id;
    $('.prevRadio').on('mousedown', '.prevRadio', function () {
      console.log( $('input[type=radio]:checked').val() );
    })
    node.on('click', function() { //click event & callback
      _this._controlEventHandler(this.id, type, sName, item.radiogroup);
    });
    
  } //End radio-button if
};

UWAMenu.prototype.initializeMenu = function() {
  $(function() {
    $('#main-menu').smartmenus();
  });
};

UWAMenu.prototype.selectedLayers = function () {
  _this = this;
  selectedLyrs = [];
  var elem, product;

    var checkedRadio = $('input:radio:checked').map(function() {
      elem = $("#" + this.id),
      radioName = elem.attr('name'),
      product = _this.extractProductName(elem);
      grpName = elem.attr('data-grpname');
      
      return {
        "id": this.id,
        "name": radioName,
        "product" : product,
        "grpName" : grpName
      };
    }).get();
   
    var checkedValues = $('input:checkbox:checked').map(function() {
      elem = $("#" + this.id),
      product = _this.extractProductName(elem);
      grpName = elem.attr('data-grpname');
      
      return {
        "id" : this.id,
        "product" : product,
        "grpName" : grpName
      };
    }).get();
    
    if (checkedRadio !== undefined && checkedRadio.length > 0) {
      var len = checkedRadio.length;
      
      for (var i = 0; i < len; i++) {
        if (checkedRadio[i].name !== "baseMap" && checkedRadio[i].product !== "none") {
          selectedLyrs.push(checkedRadio[i]);
        }
      }
    }

    if (checkedValues !== undefined && checkedValues.length > 0) {
      var len = checkedValues.length;
      
      for (var i = 0; i < len; i++) {
        selectedLyrs.push(checkedValues[i]);
      }
    }
  
  return selectedLyrs;
}

UWAMenu.prototype._controlEventHandler = function (id, type, sName, group) {
  // Collapse menu when clicking on menu items only for radio type menu items
    if (type == "radio") {
        collapseMenus();
    }

  node = $("[data-value=" + id + "]");
  var parent = sName;

  if (node.is(":checked")) {
    
    lyrSelected = this.selectedLayers();
    sessionStorage.setItem('selectedLayers', JSON.stringify(lyrSelected));
    
    if (node.attr("mapType")) { //set google base maps
      var mapType = node.attr("mapType")
      uvMap.updateMapType(mapType);
      return;
    }
   
    if (parent == "model" || parent == "sigwx" || parent == "compradarcontours" || parent == "globalirgrid" || parent == "pireps") {
      product = node.attr("data-product");
     
      if (parent == "globalirgrid" || parent == "compradarcontours") {
        parent = "WDT";
      }
     
    if (type == "check") {
     
      uvMapSlider.getValidTime({'grpName': parent, 'prodName' : product, 'id' : id});
    }  

    if (type == "radio") {
    
      if ($(node).attr("name") == group) {
        if (node.attr("data-product")) { 
         
          product = node.attr("data-product");
          
          lyrSelected = this.selectedLayers();
          console.log(lyrSelected)
          sessionStorage.setItem('selectedLayers', JSON.stringify(lyrSelected));

          if (prevId !== undefined) {

            this.removeLayerFromMap(prevId);
            this.removeSelectedLayer(prevId);
          }
         
          prevId = id;

          uvMapSlider.getValidTime({ 'grpName': parent, 'prodName': product, 'id': id, "radiogrp": group });
        }
      }
    }    
  } 
  
  else {
    var product = this.extractProductName(node),
        isGraphic = node.attr("data-graphic"),
        needsValidTimeQuery = node.attr("data-usesVT"),
        layerName = node.attr("data-name"),
        type = node.attr("type");
    
    var flightLevel = null;
    var flTemp = node.attr("data-usesFL");
    
    if (typeof flTemp !== "undefined" && flTemp !== null && flTemp === true) {
      flightLevel = thisMap.mapMenu.flightLevel;
    }
      
    var groupName = "";
    var stationId = null, stormId = null;
    var opacityValue = 100;
    groupName = node.attr("name");
    
    if (typeof groupName !== "undefined" && groupName !== null && groupName.length > 0) {
      uvMap.removeGroupLayers(groupName);
    }

    var productType = node.attr("data-layertype");
  
    uvMap.addWeatherLayers(layerName, { product: product, type: "KML", group: groupName, stationId: stationId, stormId: stormId });

    //if (productType == "kml")
    //{
    //    uvMap.addWeatherLayers(layerName, { product: product, type: "KML", group: groupName, stationId: stationId, stormId: stormId });
    //}
    //else
    //{
    //    uvMap.addWeatherLayers(layerName, { flightLevel: flightLevel, isGraphicServer: isGraphic, layerNumber: id, opacity: opacityValue, product: product, validTime: null, group: groupName });
    //}

    }
  }
  
  else { // unchecked checkbox
    if (type == "check") {
      lyrSelected = this.selectedLayers();
      sessionStorage.setItem('selectedLayers', JSON.stringify(lyrSelected));
      console.log(lyrSelected)
      console.log(sessionStorage.getItem('selectedLayers'))
      this.removeLayerFromMap(id);
       
      
    } 

    layerName = node.attr("data-name")
    var product = this.extractProductName(node);
    var productType = node.attr("data-layertype");
    if (productType == "kml") {
        uvMap.removeWeatherLayers(layerName, id, product, "KML", groupName);
    }
    else {
        uvMap.removeWeatherLayers(layerName, id, product, null, groupName);
    }
  }
};

UWAMenu.prototype.extractProductName = function (node) {
  var product = $(node).attr("data-product");
 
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
};

UWAMenu.prototype.removeLayerFromArray = function (id) {
  _this = this;
  var layerInfo;
  
  for (a = 0 ; a < animArray.length; a++) {
    if (animArray[a].id == id) {
      console.log(animArray[a].id)
      this.removeLayerFromMap(animArray[a].id);
    }
  }
};

UWAMenu.prototype.removeLayerFromMap = function (id) {
  node = $('#' + id);
  prodName = $(node).attr("data-product");
  grpName = node.attr('data-grpname');
  
  uvMapSlider.removeLayerControl(prodName, id, grpName);

};

UWAMenu.prototype.removeSelectedLayer = function (id) {
  for(var k = 0; k < selectedLyrs.length; k++) {
    if (selectedLyrs[k].id == id) {
      selectedLyrs.splice(k, 1);
    }
  }

};

// hide button
$hide_button = $("#hide_content");
$flightbutton = $("#flight_button");
$mapcanvas = $("#map_canvas");

$hide_button.on("click", function() { //toggle menu
    $("#menu_div").toggle([600]);

    if ($("#menu_div").is(":visible") && $("#wrapper").is(":visible")) {
        $("#wrapper").toggle([600]);
    }

 }); 

 
 //$("#documents a").click(function () {
 //     addTab($(this));
 // });

  $(document).on('click', '#tabs a.tab', function () {
      // Get the tab name
      var contentname = $(this).attr("id") + "_content";
     
      // hide all other tabs
      $("#content p").hide();
      $("#tabs li").removeClass("current");

      // show current tab
      $("#" + contentname).show();
      $(this).parent().addClass("current");
  });

  $(document).on('click', '#tabs a.remove', function () {
      // Get the tab name
      var tabid = $(this).parent().attr("id");
      var pathType = $(this).parent().attr("data-type");

      // remove tab and related content
      var contentname = tabid + "_content";
      $("#" + contentname).remove();
      $(this).parent().remove();

      uvMapSlider.removeFlightPath({ pathType: pathType, id: tabid });

      // if there is no current tab and if there are still tabs left, show the first one
      if ($("#tabs li.current").length == 0 && $("#tabs li").length > 0) {

          // find the first tab    
          var firsttab = $("#tabs li:first-child");
          firsttab.addClass("current");

          // get its link name and show related content
          var firsttabid = $(firsttab).find("a.tab").attr("id");
          $("#" + firsttabid + "_content").show();
      }
  });
  
  function addTab(link) {
    // If tab already exist in the list, return
    if ($("#" + $(link).attr("rel")).length != 0)
        return;

    // hide other tabs
    $("#tabs li").removeClass("current");
    $("#content p").hide();

    // add new tab and related content
    $("#tabs").append("<li class='current'><a class='tab' id='" +
        $(link).attr("rel") + "' href='#'>" + $(link).html() +
        "</a><a href='#' class='remove'>x</a></li>");

    $("#content").append("<p id='" + $(link).attr("rel") + "_content'>" +
        $(link).attr("title") + "</p>");

    // set the newly added tab as current
    $("#" + $(link).attr("rel") + "_content").show();
}

$flightbutton.on("click", function () { //toggle flight menu
    $("#wrapper").toggle([600]);

    if ($("#wrapper").is(":visible") && $("#menu_div").is(":visible")) {
        $("#menu_div").toggle([600]);
    }

});

$mapcanvas.on("click", function () { 
    collapseMenus();
});

// To colllapse the menus
function collapseMenus() {
    if ($("#menu_div").is(":visible")) {
        $("#menu_div").toggle([600]);
    }

    if ($("#wrapper").is(":visible")) {
        $("#wrapper").toggle([600]);
    }
}

// Samples to load the trips via API - In-progress
$apibutton = $("#api_button");

$apibutton.on("click", function () { 
    
    //var apiUrl = "http://core-dev.universalweather.net/api/v1/Trips/FullLegSchedule?tripNumber=116040061&fmt=json";

    //var response = await base.HttpClient.GetAsync(apiUrl);
 
    //$.post("@Url.Action('CallService','AddTripLeg')");
    //CallService("a");
});


//function CallService(checkId) {

//    $.ajax({
//        url: 'CallService',
//        type: 'POST',
//        contentType: 'application/json;',
//        data: JSON.stringify({ id: checkId }),
//        success: function (valid) {
//            if (valid) {
//                //show that id is valid 
//            } else {
//                //show that id is not valid 
//            }
//        }
//    });
//}


UWAMenu.prototype.loadAddTripForm = function () {
    _this = this;
    $("#AddTripLeg").dialog({
        autoOpen: true,
        position: { my: "center", at: "center", of: window },
        width: 720,
        resizable: false,
        title: 'Add Trip/ Leg Form',
        modal: true,
        open: function () {
            $(this).load("AddTripLeg");
        },
        buttons: {
            "Create": function () {
                _this.addTripInfo();
            },
            Cancel: function () {
                $(this).dialog("close");
            }
        }
    });
    return false;
}

UWAMenu.prototype.loadDisplayForm = function (id) {

    //$("#ViewTripLeg")
    //    .data('param_1', 'whateverdata')
    //    .dialog({
    //    autoOpen: true,
    //    position: { my: "center", at: "center", of: window },
    //    width: 720,
    //    resizable: false,
    //    title: 'View Trip/ Leg Form',
    //    modal: true,
    //    open: function () {
    //        $(this).load("ViewTripLeg");
    //    },
    //    buttons: {
    //        Cancel: function () {
    //            $(this).dialog("close");
    //        }
    //    }
    //});
    //return false;
    node = $("[id=" + id + "]");
    console.log("load display: " + id);

    uvMapSlider.flightMenuControl([{ "latDeparture": parseFloat(node.attr("data-deptlat")), "lngDeparture": parseFloat(node.attr("data-deptlong")), "latArrival": parseFloat(node.attr("data-arrlat")), "lngArrival": parseFloat(node.attr("data-arrlong")), "departureTime": node.attr("data-deptdate"), "arrivalTime": node.attr("data-arrdate"), "depICAO": node.attr("data-departure"), "arrivalICAO": node.attr("data-arrival"), "pathType": node.attr("data-pathtype"), id: node.attr("data-id") }]);

    // for a trip
    //uvMapSlider.flightMenuControl([{ "latDeparture": parseFloat(node.attr("data-deptlat")), "lngDeparture": parseFloat(node.attr("data-deptlong")), "latArrival": parseFloat(node.attr("data-arrlat")), "lngArrival": parseFloat(node.attr("data-arrlong")), "departureTime": node.attr("data-deptdate"), "arrivalTime": node.attr("data-arrdate"), "depICAO": node.attr("data-departure"), "arrivalICAO": node.attr("data-arrival"), "pathType": 'trip', "ID": node.attr("data-id") }]);
}

UWAMenu.prototype.loadDisplayLeg = function (id) {

    node = $("[id=" + id + "]");
    console.log("load leg: " + id);

    uvMapSlider.flightMenuControl([{ "latDeparture": parseFloat(node.attr("data-deptlat")), "lngDeparture": parseFloat(node.attr("data-deptlong")), "latArrival": parseFloat(node.attr("data-arrlat")), "lngArrival": parseFloat(node.attr("data-arrlong")), "departureTime": node.attr("data-deptdate"), "arrivalTime": node.attr("data-arrdate"), "depICAO": node.attr("data-departure"), "arrivalICAO": node.attr("data-arrival"), "pathType": node.attr("data-pathtype"), id: node.attr("data-id") }]);

    // for a trip
    //uvMapSlider.flightMenuControl([{ "latDeparture": parseFloat(node.attr("data-deptlat")), "lngDeparture": parseFloat(node.attr("data-deptlong")), "latArrival": parseFloat(node.attr("data-arrlat")), "lngArrival": parseFloat(node.attr("data-arrlong")), "departureTime": node.attr("data-deptdate"), "arrivalTime": node.attr("data-arrdate"), "depICAO": node.attr("data-departure"), "arrivalICAO": node.attr("data-arrival"), "pathType": 'trip', "ID": node.attr("data-id") }]);
}

UWAMenu.prototype.addTripInfo = function () {
    _this = this;
    
    var yql_url = params.yqlUrl;
    var depIcao = $('#Departure').val().toUpperCase();
    var depDate = $('#DepartureDate').val();
    var depTime = $('#DepartureTime').val();
    var arrIcao = $('#Arrival').val().toUpperCase();
    var flightLevel = $('#FL').val();
    var airSpeed = $('#Airspeed').val();
    var tripNo = $('#TripNo').val();
    var sheduleNo = $('#ScheduleNo').val();
    var rcNo = $('#RcNo').val();
    var wxHost = this.getParameters("wxHost");
    var urlDept = wxHost + "/api/airport/airport?icao=" + depIcao + "&fmt=json";
    var urlArr = wxHost + "/api/airport/airport?icao=" + arrIcao + "&fmt=json";
    var urlIcao = wxHost + "/api/airport/airport?icao=" + arrIcao + "&fmt=json";
    var latitudeDegreeDept, longitudeDegreeDept, latitudeDegreeArr, longitudeDegreeArr, arrTimeWithWind, arrDate, arrTime;
    var errorMessage;

    if (tripNo != "" && sheduleNo == "") {
        errorMessage = "Schedule No. cannot be empty.";
    }

    if (tripNo == "" && sheduleNo != "") {
        errorMessage = "Trip No. cannot be empty.";
    }

    if (errorMessage) {
        document.getElementById("addTripError").innerHTML = errorMessage;
        return false;
    }


    if ((tripNo != "" && sheduleNo != "") || rcNo != "") {
      

        $.ajax({
            url: 'GetTrips',
            type: 'GET',
            contentType: 'application/json;',
            dataType: 'json',
            data: { 'tripNo': tripNo, 'scheduleNumber': sheduleNo, 'rcNo': rcNo },
            error: function (jqXHR, textStatus, errorThrown) {
                errorMessage = "Unable to connect to AWC. Please make sure you have used a valid credentials when login.";
                document.getElementById("addTripError").innerHTML = errorMessage;
                return false;
                //console.log("error! " + textStatus + ", " + errorThrown);
            },
            success: function (trips) {

                $("#AddTripLeg").dialog("close");
                var tripDeparture = trips[0].Departure;
                var tripArrival = trips[trips.length-1].Arrival;
                var tripNo = trips[0].TripNo;

                var nodeId = tripNo + "-" + (new Date().getTime() + Math.random() + '').replace(/\D/g, '');

                $("#tabs").append("<li class='current' data-departure = " + tripDeparture + " data-arrival = " + tripArrival +
                    " id='" + nodeId + "' data-tripno='" + tripNo + "' data-type='trip'><a class='tab' href='#'>" + tripDeparture + "->" + tripArrival +
                    "</a><a href='#' class='remove'>x</a></li>");

                node = $("[id =" + nodeId + "]");

                node.on('click', function () { //click event & callback
                    _this.loadDisplayForm(nodeId);
                }).bind(this);

                var flightObject = [];

                for (i = 0; i < trips.length; i++) {
                    var trip = trips[i];

                    var curTripNo = trip.TripNo;
                    var curScheduleNo = trip.scheduleNumber;
                    var curRcNo = trip.RcNo;
                    var curDepTime = (parseInt(trip.DepartureDate.substr(6, 13))/1000).toString();
                    var curArrTime = (parseInt(trip.ArrivalDate.substr(6, 13)) / 1000).toString();

                    depIcao = trip.Departure;
                    arrIcao = trip.Arrival;

                    var latArrival = trip.LatArrival;
                    var latDeparture = trip.LatDeparture;
                    var lngArrival = trip.LngArrival;
                    var lngDeparture = trip.LngDeparture;

                    for (j = 0; j < trip.WayPoints.length; j++)
                    {
                        var flighttimedts = (parseInt(trip.WayPoints[j]["flighttimedts"].substr(6, 13)) / 1000).toString();
                        if(parseInt(flighttimedts)<0)
                        {
                            trip.WayPoints[j]["flighttimedts"] = "";
                        }
                        else
                        {
                            trip.WayPoints[j]["flighttimedts"] = flighttimedts;
                        }
                    }

                    if (i == 0) {
                        li = $("[id=" + nodeId + "]");
                        li.append("<ul id =" + "u-" + nodeId + "></ul>");
                    }

                    var wayPointString = JSON.stringify(trip.WayPoints);

                    ul = $("[id =" + "u-" + nodeId + "]");
                    ul.append("<li id='" + trip.RcNo + "' data-departure = " + depIcao + " data-arrival = " + arrIcao + " data-deptdate = " + curDepTime +
                        " data-arrdate = " + curArrTime + " data-deptlong = " + parseFloat(lngDeparture) + " data-deptlat = " + parseFloat(latDeparture) +
                        " data-arrlong = " + parseFloat(lngArrival) + " data-arrlat = " + parseFloat(latArrival) + "' data-tripno='" + curTripNo + "' data-type='trip' " +
                        " data-rcno = '" + curRcNo + " data-waypoints = '" + wayPointString + "'><a href='#'>" + depIcao + "->" + arrIcao + "</a></li>")


                    var legObj = { latDeparture: parseFloat(latDeparture), lngDeparture: parseFloat(lngDeparture), latArrival: parseFloat(latArrival), lngArrival: parseFloat(lngArrival), departureTime: curDepTime, arrivalTime: curArrTime, depICAO: depIcao, arrivalICAO: arrIcao, id: curTripNo ,pathType: "trip"};
                    flightObject.push(legObj);

                    childnode = $("[id =" + trip.RcNo + "]");

                    childnode.on('click', function () { //click event & callback
                        _this.loadDisplayLeg(trip.RcNo);
                    }).bind(this);


                    //liSubMenu = $("[data-id =" + item[i].RcNo + "] a");

                }

                uvMapSlider.flightMenuControl(flightObject);
                
            }
        });

        return true;
    }
    
    // Popup validations
    if (depIcao == "") {
        errorMessage = "Departure location cannot be empty.";
    }
    if (arrIcao == "") {
        errorMessage = errorMessage + "<br/>Arrival location cannot be empty.";
    }

    if (errorMessage) {
        document.getElementById("addTripError").innerHTML = errorMessage;
        return false;
    }

    // Get the latitude & longtitude for Departure ICAO
    $.ajax({
        url: yql_url,
        data: {
            q: "SELECT * FROM json WHERE url = '" + urlDept + "'",
            format: "json",
            jsonCompat: "new"
        },

        error: function(jqXHR, textStatus, errorThrown) {
            console.log("error! " + textStatus + ", " + errorThrown);
        },
    
        success: function (data) {
            
            try {
                if (data.query.results.json["LatitudeDegrees"]) {
                    latitudeDegreeDept = data.query.results.json["LatitudeDegrees"];
                }

                if (data.query.results.json["LongitudeDegrees"]) {
                    longitudeDegreeDept = data.query.results.json["LongitudeDegrees"];
                }
            }
            catch (err) {
                errorMessage = errorMessage + "<br/>Departure location is invalid.";
            }

            // Get the latitude & longtitude for Arrival ICAO
            $.ajax({
                url: yql_url,
                data: {
                    q: "SELECT * FROM json WHERE url = '" + urlArr + "'",
                    format: "json",
                    jsonCompat: "new"
                },

                error: function(jqXHR, textStatus, errorThrown) {
                    console.log("error! " + textStatus + ", " + errorThrown);
                },
    
                success: function (data) {
                    try {
                        if (data.query.results.json["LatitudeDegrees"]) {
                            latitudeDegreeArr = data.query.results.json["LatitudeDegrees"];
                        }

                        if (data.query.results.json["LongitudeDegrees"]) {
                            longitudeDegreeArr = data.query.results.json["LongitudeDegrees"];
                        }
                    
                        var depValidDate = _this.getValidDeptDate(depDate, depTime);
                        var getArrTimeUrl = wxHost + "/api/GFSFlightTimeEstimation/GetGFSFlightTime?lon1=" + longitudeDegreeDept +
                            "&lat1=" + latitudeDegreeDept + "&lon2=" + longitudeDegreeArr + "&lat2=" + latitudeDegreeArr + "&aSpeed=" + airSpeed +
                            "&flightLevel=" + flightLevel + "&validTime=" + depValidDate + "&fmt=json";
                        }
                        catch (err) {
                            errorMessage = errorMessage + "<br/>Departure location is invalid.";
                        }


                    if (errorMessage) {
                        document.getElementById("addTripError").innerHTML = errorMessage;
                        return false;
                    }
                    else {
                        $("#AddTripLeg").dialog("close");
                    }


                    $.ajax({
                        url: yql_url,
                        data: {
                            q: "SELECT * FROM json WHERE url = '" + getArrTimeUrl + "'",
                            format: "json",
                            jsonCompat: "new"
                        },

                        error: function(jqXHR, textStatus, errorThrown) {
                            console.log("error! " + textStatus + ", " + errorThrown);
                        },
    
                        success: function (data) {

                            if (data.query.results.json["timeWithWind"]) {
                                arrTimeWithWind = data.query.results.json["timeWithWind"];
                            }

                            var depEpoch = uvMapSlider.convertTimeToEpoch(depDate, depTime);
                            var arrEpoch = _this.getArrDate(depDate, depTime, arrTimeWithWind); 

                            var nodeId = "GC-" + depIcao + "-" + arrIcao + "-" + (new Date().getTime() + Math.random() + '').replace(/\D/g, '');
                            $("#tabs").append("<li class='current' data-departure = " + depIcao + " data-arrival = " + arrIcao + " data-deptdate = " + depEpoch +
                                " data-arrdate = " + arrEpoch + " data-deptlong = " + parseFloat(longitudeDegreeDept) + " data-deptlat = " + parseFloat(latitudeDegreeDept) +
                                " data-arrlong = " + parseFloat(longitudeDegreeArr) + " data-arrlat = " + parseFloat(latitudeDegreeArr) +
                                " data-fl = " + flightLevel + " data-airspeed = " + airSpeed + " id='" + nodeId + "' data-type='GC' ><a class='tab' href='#'>" + "GC:" + depIcao + "->" + arrIcao +
                                "</a><a href='#' class='remove'>x</a></li>");


                            node = $("[id=" + nodeId + "]");

                            //Draw the route at the time of creating the menu item
                            uvMapSlider.flightMenuControl([{ "latDeparture": parseFloat(node.attr("data-deptlat")), "lngDeparture": parseFloat(node.attr("data-deptlong")), "latArrival": parseFloat(node.attr("data-arrlat")), "lngArrival": parseFloat(node.attr("data-arrlong")), "departureTime": node.attr("data-deptdate"), "arrivalTime": node.attr("data-arrdate"), "depICAO": node.attr("data-departure"), "arrivalICAO": node.attr("data-arrival"), "pathType": "GC", "id": nodeId }]);
                            
                            node.on('click', function () { //click event & callback
                                _this.loadDisplayForm(nodeId);
                            }).bind(this);
                        }
                    });
                    
                }

            });
        }

    });

}

UWAMenu.prototype.getValidDeptDate = function (dateValue, timeValue) {
    var departureDate = (new Date(dateValue.replace("-", ","))).getDate();
    var deptTime = timeValue.replace(":", "");
    var zuluHours;

    if (deptTime <= 0300)
    {
        zuluHours = 00;
    }
    else if (deptTime <= 0900)
    {
        zuluHours = 06;
    }
    else if (deptTime <= 1500) {
        zuluHours = 12;
    }
    else if (deptTime <= 2100) {
        zuluHours = 18;
    }
    else {
        zuluHours = 00;
        departureDate = departureDate + 1;
    }
    
    return departureDate + "/" + zuluHours + "Z";
}

UWAMenu.prototype.getArrDate = function (depDateValue, deptimeimeValue, arrTimeWithWind) {

    var departureEpoch = uvMapSlider.convertTimeToEpoch(depDateValue, deptimeimeValue);

    var hours = Math.floor(arrTimeWithWind);
    var minutes = Math.round((arrTimeWithWind - Math.floor(arrTimeWithWind)) * 60);
    var timeWithWindSeconds = (hours * 60 * 60) + (minutes*60);

    var arrivalDateEpoch = parseInt(departureEpoch) + parseInt(timeWithWindSeconds);
    console.log(arrivalDateEpoch);

    return arrivalDateEpoch;
    }

UWAMenu.prototype.addTimeToEpoch = function (epochValue, timeValue) {

    timeValue = parseFloat(timeValue.replace(":", "."));
    var hours = Math.floor(timeValue);
    var minutes = Math.round((timeValue - Math.floor(timeValue)) * 60);
    var timeWithWindSeconds = (hours * 60 * 60) + (minutes * 60);

    var finalEpoch = parseInt(epochValue) + parseInt(timeWithWindSeconds);

    return finalEpoch;
}

// this method is not in use 
UWAMenu.prototype.getArrTime = function (depDateValue, deptimeimeValue, arrTimeWithWind) {
    var departureDate = (new Date((depDateValue.replace("-", ",")).replace("/", ",")));
    var minutes = Math.round((arrTimeWithWind - Math.floor(arrTimeWithWind)) * 60);
    var hours = Math.floor(arrTimeWithWind);
    var depHours = deptimeimeValue.substring(0, 2);
    var depMin = deptimeimeValue.substring(3, 5);

    var arrivalHours = parseInt(depHours) + parseInt(hours);
    var arrivalMin = parseInt(depMin) + parseInt(minutes);
    var arrivalDate;

    if (arrivalMin >= 60) {
        arrivalHours = arrivalHours + 1;
        arrivalMin = arrivalMin - 60;
    }

    if (arrivalHours >= 24) {
        arrivalHours = arrivalHours - 24;
    }

    return String("00" + (arrivalHours)).slice(-2) + ":" + String("00" + (arrivalMin)).slice(-2);
}


UWAMenu.prototype.getParamByName = function (name, url) {
    if (!url) url = window.location.href;
    name = name.replace(/[\[\]]/g, "\\$&");
    var regex = new RegExp("[?&]" + name + "(=([^&#]*)|&|#|$)"),
        results = regex.exec(url);
    if (!results) return null;
    if (!results[2]) return '';
    return decodeURIComponent(results[2].replace(/\+/g, " "));

}

UWAMenu.prototype.getParameters = function (paraName) {

    if (paraName == "wxHost")
    {
        var wxHost = this.getParamByName("wxHost");

        if (wxHost == null) {
            if (typeof params != "undefined" && typeof params.wxHost != "undefined") {
                wxHost = params.wxHost;
            }
            else {
                wxHost = "https://weather.universalweather.com";
            }
        }

        return wxHost;
    }
    if (paraName == "wxTileHost") {
        var wxTileHost = this.getParamByName("wxTileHost");

        if (wxTileHost == null) {
            if (typeof params != "undefined" && typeof params.wxTileHost != "undefined") {
                wxTileHost = params.wxTileHost;
            }
            else {
                wxTileHost = "https://wxtiles.universalweather.com";
            }
        }

        return wxTileHost;
    }

    //Edited by: Lakmal - 20160722
    //Introducing  new parameter menuType
    if (paraName == "menuType") {
        var menuType = this.getParamByName("menuType");

        if (menuType == null) {
            if (typeof params != "undefined" && typeof params.menuType != "undefined") {
                menuType = params.menuType;
            }
            else {
                menuType = "vertical";
            }
        }

        return menuType;
    }

    return "";
}