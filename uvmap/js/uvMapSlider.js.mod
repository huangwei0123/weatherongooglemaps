
// global variables
var tsStore = [];
var tempStore = [];
var completeArray;

var sliderMBMap = [1000, 850, 700, 600, 500, 400, 300, 250, 200, 150, 100];
var sliderFLMap = ["sfc", 50, 100, 140, 180, 240, 300, 340, 390, 450, 530];
  
$('[data-toggle="popover"]').on('click', function (e) {
  $('[data-toggle="popover"]').not(this).popover('hide');
});
 
$('html').on('click', function(e) {
  if (typeof $(e.target).data('original-title') == 'undefined' &&
    !$(e.target).parents().is('.popover.in')) {
    $('[data-original-title]').popover('hide');
  }
});

UWATimeline = function () {
  this.from;
  this.minT;
  this.to;
  this.maxT;
  this.rangeSlider = $("#time_slider");
  this.grid = true;
  this.grid_num = 0;
  this.from_shadow;
  this.countNow = 0;
  this.toOld = this.to;
  this.fromOld = this.from;
  this.maxTOld = this.maxT;
  this.minTOld = this.minT;
  this.btnClick;
  this.validTimes = [];
  this.hourLabelsArray = [];
  this.dayLabelsArray = [];
  this.tickMarkArray = [];
  this.tickMarkArray = [];
  this.tickMarkDays = [];
  this.animInterval;
  this.startOfHour;
  this.endOfHour;
  this.beginOfEndHour;
  this.animState = false;
  this.isPaused = false;
  this.indexCounter;
  this.imgTimeStamps = [];
  this.timeStampArray = [];
  this.optObj;
  this.optObjArray = [];
  this.layerTSArray = [];
  this.layerArray = {};
  this.imgLengthArray = [];
  this.imgOArray = [];
  this.fullImgArray = [];
  this.imgTSArray = [];
  this.validArray = [];
  this.nowPercentage;
  this.defaultRange = true;
  this.initTLState = true;
  this.setAtIndex;
  this.initialOMTCreate = true;
  this.populatedIndex;
  this.airmetTS;
  this.firstStationaryTS = 0; 
 
  /* Animation variables */
  this.completeImgArray = [];
  this.completeTSArray = [];
  this.imgOverlay;
  this.animStatus;
  this.loadStatus = false;
  this.imgTSArr = [];
  this.slider;
  this.contextInstance;

  /* Animation Speed */
  this.animationSpeed;
  this.animationDuration; 

  /* Temp Storage */
  this.stationaryLayers = [];
  this.loadedLayers = [];
  this.selectedLayers = [];
  this.sliderPrevPos; // check use
  this.prevSliderTS;


  /* Flight Level Slider */
  this.topValArray = [];
  this.bottomValArray = [];
  this.popOver;
  this.topVal = $("#top_val");
  this.bottomVal = $("#bottom_val");
  this.selectedArrayVal = "FL";
  this.activeSliderArr  = sliderFLMap;
  this.openPopup;
  this.initFLState = true;
  this.MBSpan = $('#mb_option');
  this.uiValue;
  this.handlePosition = 0;
  this.prevValue;
  this.prevIndex;
  this.min = 0;
  this.max = this.activeSliderArr.length - 1;
  this.value = 3;
  this.maxIndex;
  this.minIndex;
  this.handleIndex;
  this.flightLevelVal = "FL140";
  this.handleValue = 3;
  this.initFlightLevel = true;
  this.completeArr = [];
  this.changeFLUnitsStatus = false;

  /* KML Layers */
  this.KMLFullArray = [];
  this.KMLCompleteArray = [];

  /* Flight Path */
  this.depTime;// = 1464868800; 
  this.arrTime;// = 1464897600;  
  this.arrPixel;
  this.depPixel;
  this.sliderIconStatus = false;
  this.depArrStatus = false; // check if there is dep and arrival.CHANGE to FALSE once integrated
  this.flightPlanCoordinates = [];
  this.flightPlanWaypoints = [];
  this.depLon;
  this.depLat;
  this.arrLon;
  this.arrLat;
  this.depICAO;
  this.arrivalICAO;
  this.departurePoint; 
  this.arrivalPoint;
  this.flightPathActive = false;
  this.pathObj;
  this.flightPath = [];
  this.flightPathJoin;
  this.flightPathLegs = [];
  this.airportMarkers = [];
  this.arrEnd = false;
  this.depEnd = false;

  /* PIREPs */
  this.heatmap;
  this.pointArray;
  this.dataArray = [];
  this.gradientArr = [];
  this.jsonData;
  this.topPIREPAlt;
  this.lowerPIREPAlt;
  this.PIREPData;
  this.PIREPMarker;
  this.initPIREPLoad = true;
  this.PIREPMarkerArray = [];
  this.pirepIconURL;
  this.oms;
  this.pirepSelected = false;

  /* Model Timestamps and Legends */
   this.prevTS;

  $('[data-toggle="popover"]').popover({
      html : true,
      placement : 'right',
      trigger : 'click'
  });

}; // End: UWATimeline() constructor

// UTC timezone getter & setter
UWATimeline.prototype.setZone = function (z) {
  this.zone = z;
}

UWATimeline.prototype.getZone = function () {
  return this.zone;
}

// Add timeline to interface
UWATimeline.prototype.addTimeline = function () {
 
  UWAThis = this;
  this.setZone(0);
  this.defaultTimeRange();

  this.minT = this.getMinT();
  this.maxT = this.getMaxT();
  this.from = this.minT;
  this.to = this.maxT;
  this.slider = $('.slider')
  this.checkTimeVal();  
  
  this.rangeSlider.ionRangeSlider({
    type: 'double',
    min: this.minT,
    max: this.maxT,
    from: this.from,
    to: this.to,
    grid: this.grid,
    grid_num: this.grid_num,
    force_edges: true,
    from_min: this.minBracketLimit(),
    //to_max: this.maxBracketLimit(),
    prettify: function (num) {
      var m = moment(num, "X");
      m = m.utc().add(UWAThis.getZone(), "hours");
      return m.format("HH:mm");
    },

    onFinish: function (data) {
      $(".irs-from").css("visibility", "hidden");
      $(".irs-to").css("visibility", "hidden");
     
      if (data.from % 100 !== 00 ) { //round off seconds
        data.from -= data.from % 100
      }

      if (data.to % 100 !== 00 ) { //round off seconds
        data.to -= data.to % 100
      }
      UWAThis.toOld = UWAThis.getTo();
      UWAThis.setTo(data.to);
      UWAThis.setFrom(data.from);

      if (UWAThis.defaultRange == true) {
        UWAThis.defaultRange = false;
      }

      s = sessionStorage.getItem('selectedLayers');
      s = JSON.parse(s);
      
      UWAThis.selectedLayers = s
      
      if (UWAThis.selectedLayers !== undefined && UWAThis.selectedLayers !== null && UWAThis.selectedLayers.length > 0) {
        UWAThis.clearTileLayersOnMap();
      }

      if (UWAThis.animState == true) {
        rightBracketPos = UWAThis.timeToPixels(UWAThis.getTo());
        UWAThis.stopAnimation()
        UWAThis.playAnimation();
      }
      
      UWAThis.dragTLSlider();
      UWAThis.addStationaryLayer();
    },
    
    onChange: function (data) {
      $(".irs-from").css("z-index", "5");
      $(".irs-to").css("z-index", "5");
      $(".irs-single").css("z-index", "5");

      $(".irs-slider.from").mousedown(function() {
        $(".irs-from").css("visibility", "visible");
      });

      $(".irs-slider.to").mousedown(function() {
        $(".irs-to").css("visibility", "visible");
      });

    } 
  });
   
  this.addTimeLineIcons(); // add timeline icons
    
  if (this.getTickMarks() == "days") {
    this.dayTickMarks();
  }
  else if (this.getTickMarks() == "6hours") {
    this.hourTickMarks();
  }
  else if (this.getTickMarks() == "hours") {
    this.hourTickMarks();
  }
  
  this.loadFLSlider();
  this.addSlider();
  $('.slider').css("left", this.nowPercentage +"%"  );
  //this.createFlightPath();
  //this.setAirplaneOffset();

  
  this.dragTLSlider(); 

  this.sliderPrevPos = $('.slider').position().left;
  this.prevSliderTS = this.getSliderTimeStamp(this.sliderPrevPos);
  this.addTLSliderLabel();

  this.animSpeedInit();

  this.zoomChange();

}; //End: addTimeline(); 

UWATimeline.prototype.getCurrentTime = function() {
  this.timeNow = moment().format("X");
  return parseFloat(this.timeNow);
} //End: getCurrentTime()

UWATimeline.prototype.defaultTimeRange = function() {
  var currentTime = this.getCurrentTime(),
 //   minTime = currentTime - (6 * 3600);
  // maxTime = currentTime + (24 * 3600);
    minTime = currentTime - (6 * 3600);
    maxTime = currentTime + (30 * 3600);

    this.setFrom(minTime);
    this.setTo(maxTime);

  var startOfHour = moment.unix(minTime).startOf("hour").format("X"),
      beginOfEndHour = moment.unix(maxTime).startOf("hour").format("X"),
      endOfHour = (moment.unix(maxTime).endOf("hour") + 1) / 1000;

  this.setMinT(minTime);
  this.setMaxT(maxTime);


} //End: defaultTimeRange()

// Calculate elements positions on timeline
UWATimeline.prototype.calcPercentage = function (timeVal, typeTime) {

  this.timeVal = timeVal;
  this.typeTime = typeTime;
  var percentTimeVal;

  if (this.typeTime == "now") {

    if(((this.minT || this.from) < timeVal) && ((this.maxT || this.to) > timeVal)) {
      //current time in middle of min and max time
      var timeDiff = this.maxT - this.minT;
      var animStartDiff = Math.abs(timeVal - this.minT);
      var animEndDiff = Math.abs(timeVal - this.maxT);
      var timeCalcDiff = Math.abs(timeVal - this.minT);
     
      percentTimeVal = (timeCalcDiff / timeDiff) * 100;
      return parseFloat(percentTimeVal.toFixed(9));
    }
    else if (((this.minT || this.to) > timeVal) && ((this.maxT || this.to) > timeVal)) {
      //min and max time greater than current time
      return false;
    } 
    else if (((this.minT || this.from) < timeVal) && ((this.maxT || this.to) < timeVal)) {
      //min and max less than current time
      return false;
    } 

  } //End: if (this.typeTime == "now")

  if (this.typeTime = "tickMarkArray") {
   var minTUTCZone = moment.unix(this.minT).utc().add(this.getZone(), "hours").format("X");
   var maxTUTCZone = moment.unix(this.maxT).utc().add(this.getZone(), "hours").format("X"); 
   var timeDiff = maxTUTCZone - minTUTCZone;
   timeCalcDiff = Math.abs(timeVal - minTUTCZone);

    percentTimeVal = (timeCalcDiff / timeDiff) * 100;
    return percentTimeVal;
  }

}; //End calcPercentage()

UWATimeline.prototype.convertToFakePercent = function (real) {
  var timeSlider = $("#time_slider").data('ionRangeSlider');
  var full = 100 - timeSlider.coords.p_handle;
  return real / 100 * full;
}

//Configure timeline values to be rendered

UWATimeline.prototype.checkTimeVal = function() {
  this.maxTOld = this.maxT;
  this.minTOld = this.minT;

  this.minT = this.getMinT();
  this.maxT = this.getMaxT();
  
  var duration = this.maxT - this.minT;
  duration = (moment.duration(duration).asHours()) * 1000; // in hours

  this.startOfHour = (moment.unix(this.minT).startOf("hour").format("X"));
  this.beginOfEndHour = (moment.unix(this.maxT).startOf("hour").format("X"));
  this.endOfHour = (moment.unix(this.maxT).endOf("hour") + 1) / 1000;
  var timeStamp, hoursFormat, nextHour;
    
    if (duration <= 6 || this.getTickMarks() == "hours") {
      //less than 6hrs
     
      var currentDayStart = moment.unix(this.minT).utc().add(this.getZone(),'hours').startOf("day") / 1000; //0000hrs
      var currentDayEnd = (moment.unix(this.maxT).utc().add(this.getZone(),'hours').endOf("day") + 1) / 1000; //2400hrs  

      startOfHour = (moment.unix(this.minT).utc().startOf("hour").add(this.getZone(),"hours").format("X"));
      endOfHour = (moment.unix(this.maxT).utc().endOf("hour").add(this.getZone(),"hours")+1)/1000;
      beginOfEndHour = (moment.unix(this.maxT).utc().startOf("hour").add(this.getZone(),"hours").format("X"));
      
      var minTUTC = moment.unix(this.minT).utc().add(this.getZone(), "hours").format("X");
      var maxTUTC = moment.unix(this.maxT).utc().add(this.getZone(), "hours").format("X");
      var zoneTime = moment.unix(currentDayStart).utc().add(this.getZone(), "hours").format("X");
      this.tickMarkArray = [];
    
      var startHrTick = moment.unix(minTUTC).utc().format("HH:mm");
      var endHrTick =  moment.unix(maxTUTC).utc().format("HH:mm");
      this.tickMarkArray.push({"hr": startHrTick, "timeStamp": minTUTC},
                              {"hr": endHrTick,   "timeStamp": maxTUTC}); 
      
     if (this.minT > startOfHour) { startHourTS = startOfHour; }
     if (this.maxT > beginOfEndHour) { endHourTS = endOfHour; }
    
    // var newDuration = endHourTS - startHourTS;
    var newDuration = endOfHour - startOfHour;
     this.noOfHours = moment.duration(newDuration).asHours() * 1000;
     
      for (var x = 1; x < this.noOfHours; x++) {
        timestamp = parseInt(startOfHour) + (x * 3600);
        if (timestamp > maxTUTC) { return null; }
        hourVal = moment.unix(timestamp).utc().format("HH:mm");
        this.tickMarkArray.push({"hr": hourVal, "timeStamp": timestamp});
      } //End: for loop
           
      this.grid_num = 1;
      this.setTickMarks("hours");
         
    } //End: if (duration <= 6)

    else if ((duration > 6) && (duration <= 24) || this.getTickMarks() == "6hours") {
      
      var timeStamp, hrVal;
      var currentDayStart = moment.unix(this.minT).utc().add(this.getZone(),'hours').startOf("day") / 1000; //0000hrs
      var currentDayEnd = (moment.unix(this.maxT).utc().add(this.getZone(),'hours').endOf("day") + 1) / 1000; //2400hrs
    
      var minTUTC = moment.unix(this.minT).utc().add(this.getZone(), "hours").format("X");
      var maxTUTC = moment.unix(this.maxT).utc().add(this.getZone(), "hours").format("X");
      var zoneTime = moment.unix(currentDayStart).utc().add(this.getZone(), "hours").format("X");
      this.tickMarkArray = [];
    
    
      var startHrTick = moment.unix(minTUTC).utc().format("HH:mm");
      var endHrTick =  moment.unix(maxTUTC).utc().format("HH:mm");
      this.tickMarkArray.push({"hr": startHrTick, "timeStamp": minTUTC},
                              {"hr": endHrTick,   "timeStamp": maxTUTC});
      
      minhourStart00 = zoneTime - (this.getZone() * 3600);
      minhourStart06 = minhourStart00 + (6 * 3600);
      minhourStart12 = minhourStart00 + (12 * 3600);
      minhourStart18 = minhourStart00 + (18 * 3600);
      minhourStart24 = minhourStart00 + (24 * 3600);
      
      if (minTUTC < minhourStart24) { // min time current day
      
        if (minTUTC < minhourStart06 && maxTUTC > minhourStart06 ) {
          this.tickMarkArray.push({"hr": "06:00", "timeStamp": minhourStart06});
        }
        if (minTUTC < minhourStart12 &&  maxTUTC > minhourStart12) {
           this.tickMarkArray.push({"hr": "12:00", "timeStamp": minhourStart12}); 
        }
        if (minTUTC < minhourStart18 && maxTUTC > minhourStart18) {
          this.tickMarkArray.push({"hr": "18:00", "timeStamp": minhourStart18});
        }
        if (minTUTC < minhourStart24 && maxTUTC > minhourStart24) {
          this.tickMarkArray.push({"hr": "00:00", "timeStamp": minhourStart24});
        }
      }
      
      if (maxTUTC > minhourStart24) { // max time next day
         maxHour06 = minhourStart24 + (6 * 3600);
         maxHour12 = maxHour06 + (6 * 3600);
         maxHour18 = maxHour12 + (6 * 3600);
         maxHour24 = maxHour18 + (6 * 3600);

        if (maxTUTC > maxHour06) {
         this.tickMarkArray.push({"hr": "06:00", "timeStamp": maxHour06});
        }
        if (maxTUTC > maxHour12) {
          this.tickMarkArray.push({"hr": "12:00", "timeStamp": maxHour12});
        }
        if (maxTUTC > maxHour18) {
          this.tickMarkArray.push({"hr": "18:00", "timeStamp": maxHour18});
        }
        if (maxTUTC > maxHour24) {
          this.tickMarkArray.push({"hr": "00:00", "timeStamp": maxHour24});
        }
      }
         
      this.grid_num = 1;
      this.setTickMarks("6hours");
    } // End: else if
  
  
    else if (duration > 24 || this.getTickMarks() == "days") { // greater than a day
  
      var minTUTC = moment.unix(this.minT).utc().add(this.getZone(), "hours") / 1000;
      var maxTUTC = moment.unix(this.maxT).utc().add(this.getZone(), "hours") / 1000;
      var currentDayStart = moment.unix(this.minT).utc().add(this.getZone(),'hours').startOf("day") / 1000; //0000hrs
      var currentDayEnd = (moment.unix(this.maxT).utc().add(this.getZone(),'hours').endOf("day") + 1) / 1000; //2400hrs
      var zoneTime = moment.unix(currentDayStart).utc().add(this.getZone(), "hours").format("X");
      this.tickMarkDays = [];

      //add start and end time to array
      hrMinVal = moment.unix(minTUTC).utc().format("MM/DD"); //min value in month day
      hrMaxVal = moment.unix(maxTUTC).utc().format("MM/DD"); //max value in month day
      dayMinVal = moment.unix(minTUTC).utc().format("HH:mm"); //min value in hours 
      dayMaxVal = moment.unix(maxTUTC).utc().format("HH:mm"); //max value in hours
      
      this.tickMarkDays.push({"hr" : hrMinVal, "timeStamp" : minTUTC, "date" : dayMinVal },
                            {"hr" : hrMaxVal, "timeStamp" : maxTUTC, "date" : dayMaxVal});

      currentDayStart00 = zoneTime - (this.getZone() * 3600);

      if (maxTUTC > currentDayStart00) {
        var i = 1;
        var dayValue = currentDayStart00;
        
        while ( (maxTUTC > (dayValue + (i * 24 * 3600)))) {
          var nxtDay = dayValue + (i * 24 * 3600)
          var date = moment.unix(nxtDay).utc().add(this.getZone(), "hours").format("MM/DD");
          this.tickMarkDays.push({"date": date, "timeStamp" : nxtDay});  
          i++;  
        } //End: while loop
      
      }

      this.grid_num = 1
      this.setTickMarks("days");
    } //End: else if (duration > 24)

  } //End: checkTimeVal()

UWATimeline.prototype.addNow = function() {
  var currentTime = this.getCurrentTime();
  var positionPercent = this.calcPercentage(currentTime, 'now');
 
  if ((!isNaN(positionPercent) && positionPercent !== false)) {
    var positionPercentFake = this.convertToFakePercent(positionPercent)
    
    $('.irs').eq(1).append('<span class="timeNow"><img src="http://origin2.universalweather.net/api/weather/wxportal?imageName=N"/></span>');
    $('.timeNow').css('left', positionPercentFake +'%');
    this.nowPercentage = positionPercentFake;
  } 
  else if (positionPercent == false) {
    return;
  }
} // End: addNow()

UWATimeline.prototype.setMinT = function(minT) {
  this.minT = parseInt(minT);
}
UWATimeline.prototype.getMinT = function() {
  return this.minT;
}
UWATimeline.prototype.setMaxT = function(maxT) {
  this.maxT = parseInt(maxT);
}
UWATimeline.prototype.getMaxT = function() {
  return this.maxT;
}
UWATimeline.prototype.setFrom = function(from) {
  this.from = from;
}
UWATimeline.prototype.getFrom = function() {
  return this.from;
}
UWATimeline.prototype.setTo = function(to) {
  this.to = to;
}
UWATimeline.prototype.getTo = function() {
  return this.to;
}

// Update and Redraw Timeline 
UWATimeline.prototype.updateTime = function () {

  this.rangeSliderData = $("#time_slider").data("ionRangeSlider");
  
   this.rangeSliderData && this.rangeSliderData.update({
      min: this.minT,
      max: this.maxT,
      from: this.getFrom(),
      to: this.getTo(),
      grid_num: this.grid_num,
      from_min: this.minBracketLimit(),
      //to_max: this.maxBracketLimit()
  });
  
  if (this.getTickMarks() == "6hours") { 
    this.hourTickMarks(); 
  }
  if (this.getTickMarks() == "days") {
    this.dayTickMarks();
  }
  if (this.getTickMarks() == "hours") { 
    this.hourTickMarks(); 
  }

  this.bracketRangeVisibility();
  this.addTimeLineIcons();
  

} // End updateTime()

UWATimeline.prototype.nowButton = function(btnClick) {

 this.addSlider();
  this.btnClick = btnClick;

 // if (this.btnClick == "nowBtn") {
  this.minT = this.getMinT(); 
  this.maxT = this.getMaxT();

  this.minT = moment.unix(this.minT).utc().add(this.getZone(), 'hours').format("X");
  this.maxT = moment.unix(this.maxT).utc().add(this.getZone(), 'hours').format("X");

  currentTime = this.getCurrentTime();

  var timeDiff = this.maxT- this.minT;
  var halfTimeDiff = timeDiff / 2;

 
  this.minT = this.getCurrentTime() - halfTimeDiff;
  this.maxT = this.getCurrentTime() + halfTimeDiff;

  this.checkTimeVal();
  this.updateTime();
  this.addSlider();
  this.dragTLSlider();
  sliderPos = this.timeToPixels(this.prevSliderTS);
  $('.slider').css("left", this.nowPercentage +"%"); 
  $('.irs').eq(0).append('<div id="timeTooltip"></div>');
  $('#timeTooltip').css("left", this.nowPercentage +"%"); 
  this.TLSliderLabelTime();

  if (this.depArrStatus == true) { // departure and arrival time present
    this.addDepArrIcons();
  } 
  this.checkSliderIconType();
 
}; // End: nowButton()

UWATimeline.prototype.addTimeLineIcons = function () {
  this.addNow();
  this.startEndDateLabel(); 
  this.hideVisible();  
}; // End: addIcons()


UWATimeline.prototype.hideVisible = function () {
  if ($("irs-from")) {
      $('.irs-from').css({visibility:"hidden"})
      $('.irs-to').css({visibility:"hidden"})
   }
}; //End: hideVisible()

UWATimeline.prototype.startEndDateLabel = function () {
  var strDate, endDate, strLabel, endLabel;

  if (this.getTickMarks() == "days") {
    strDate = moment.unix(this.minT).utc().add(this.getZone(), "hours").format("MM/DD");
    endDate = moment.unix(this.maxT).utc().add(this.getZone(), "hours").format("MM/DD");
  } else {
    strDate = moment.unix(this.minT).utc().add(this.getZone(), "hours").format("MM/DD");
    endDate = moment.unix(this.maxT).utc().add(this.getZone(), "hours").format("MM/DD");
  }
    
  strLabel = '<span class="startDate">' + strDate + '</span>';
  endLabel = '<span class="endDate">' + endDate + '</span>';

  $('span.irs').eq(1).append(strLabel, endLabel);

}; // End: startEndDateLabel

UWATimeline.prototype.bracketsExtent = function () {
  //this.removeFlightPath({"pathType": "trip", id: 342341});//FOR TEST PURPOSES REMOVE

  this.to = this.getTo();
  this.from = this.getFrom();
  this.maxT = this.to;
  this.minT = this.from;
  
  if (this.minTOld == this.getMinT() && this.maxTOld == this.getMaxT()) {
    return;
  }
    
  this.checkTimeVal();
  this.updateTime();
  this.stopAnimation();
  this.clearTileLayersOnMap();
  this.addSlider();
  this.dragTLSlider();

  var sliderPos = this.timeToPixels(this.prevSliderTS);
  
  if(this.animState == true) {
   // return;
  }

  $('.slider').css("left", sliderPos); 
  //$('.irs').eq(0).append('<div id="timeTooltip" style="top: -120%;"></div>');
  $('#timeTooltip').css("left", sliderPos); 
  this.TLSliderLabelTime();

  this.addStationaryLayer();

  if (this.depArrStatus == true) { // departure and arrival time present
    this.addDepArrIcons();
  }
  this.checkSliderIconType();
}; //End: bracketsExtent()

UWATimeline.prototype.bracketRangeVisibility = function () {
  
  if (this.from < this.minT && this.to > this.minT) {
    $(".irs-slider.from").css("visibility", "hidden"); //left bracket visibility
  } 

  if (this.to < this.minT) {
     $(".irs-slider.from").css("visibility", "hidden");
     $(".irs-slider.to").css("visibility", "hidden");
     $(".irs-bar").css("visibility", "hidden");
  }

  if (this.to > this.maxT) {
    $(".irs-slider.to").css("visibility", "hidden");
  }

  if (this.from > this.maxT && this.to > this.maxT) {
    $(".irs-slider.from").css("visibility", "hidden");
    $(".irs-slider.to").css("visibility", "hidden");
    $(".irs-bar").css("visibility", "hidden");
  }
}; //End: bracketRangeVisibility()

UWATimeline.prototype.timeZoneInit = function () {
  $("#timeZoneSelect").val("0000");
};

UWATimeline.prototype.setTimeZone = function (option) {
    this.sliderPrevPostion();

  switch (option) {
    case  "0000" : this.setZone(0); this.checkTimeVal(); this.updateTime(); break;
    case "+0100" : this.setZone(1); this.checkTimeVal(); this.updateTime(); break;
    case "+0200" : this.setZone(2); this.checkTimeVal(); this.updateTime(); break;
    case "+0300" : this.setZone(3); this.checkTimeVal(); this.updateTime(); break;
    case "+0330" : this.setZone(3.5); this.checkTimeVal(); this.updateTime(); break;
    case "+0400" : this.setZone(4); this.checkTimeVal(); this.updateTime(); break;
    case "+0430" : this.setZone(4.5); this.checkTimeVal(); this.updateTime(); break;
    case "+0500" : this.setZone(5); this.checkTimeVal(); this.updateTime(); break;
    case "+0600" : this.setZone(6); this.checkTimeVal(); this.updateTime(); break;
    case "+0700" : this.setZone(7); this.checkTimeVal(); this.updateTime(); break;
    case "+0800" : this.setZone(8); this.checkTimeVal(); this.updateTime(); break;
    case "+0900" : this.setZone(9); this.checkTimeVal(); this.updateTime(); break;
    case "+1000" : this.setZone(10); this.checkTimeVal(); this.updateTime(); break;
    case "+1100" : this.setZone(11); this.checkTimeVal(); this.updateTime(); break;
    case "+1200" : this.setZone(12); this.checkTimeVal(); this.updateTime(); break;
    case "-1200" : this.setZone(-12); this.checkTimeVal(); this.updateTime(); break;
    case "-1100" : this.setZone(-11); this.checkTimeVal(); this.updateTime(); break;
    case "-1000" : this.setZone(-10); this.checkTimeVal(); this.updateTime(); break;
    case "-0900" : this.setZone(-9); this.checkTimeVal(); this.updateTime(); break;
    case "-0800" : this.setZone(-8); this.checkTimeVal(); this.updateTime(); break;
    case "-0700" : this.setZone(-7); this.checkTimeVal(); this.updateTime(); break;
    case "-0600" : this.setZone(-6); this.checkTimeVal(); this.updateTime(); break;
    case "-0500" : this.setZone(-5); this.checkTimeVal(); this.updateTime(); break;
    case "-0430" : this.setZone(-4.5); this.checkTimeVal(); this.updateTime(); break;
    case "-0400" : this.setZone(-4); this.checkTimeVal(); this.updateTime(); break;
    case "-0330" : this.setZone(-3.5); this.checkTimeVal(); this.updateTime(); break;
    case "-0300" : this.setZone(-3); this.checkTimeVal(); this.updateTime(); break;
    case "-0200" : this.setZone(-2); this.checkTimeVal(); this.updateTime(); break;
    case "-0100" : this.setZone(-1); this.checkTimeVal(); this.updateTime(); break;
  } //End: switch
  
  this.addSlider();
  this.dragTLSlider();
  this.TLSliderTimeToPixels()
  this.addTLSliderLabel();
  
}; // End: setTimeZone()

UWATimeline.prototype.setTickMarks = function (tickVal) {
  this.tickVal = tickVal;
};

UWATimeline.prototype.getTickMarks = function (value) {
  return this.tickVal;
};

UWATimeline.prototype.hourTickMarks = function () {
  var positionPercent, tickLabel, html = '';

  $('span.irs-grid-pol').remove();
  $('span.irs-grid-text').remove(); // remove default values

 for (var i = 0; i < this.tickMarkArray.length; i++) {
    positionPercent = this.calcPercentage(this.tickMarkArray[i]["timeStamp"], "tickMarkArray");
    tickLabel = this.tickMarkArray[i]["hr"];
   
    $('.irs-grid').append('<span class="irs-grid-pol js-grid-label-' + i + '" style="left:'+ positionPercent +'%;"></span>'); 
    $('.irs-grid').append('<span class="irs-grid-text js-grid-text6-' + i + '" style="left:' + positionPercent + '%;">' + tickLabel + '</span>')
    var grid_text = '.js-grid-text6-' + i +'';
    $(grid_text).css("margin-left","-12px");

  }  //End: for loop

} //End: 6hrTickMarks

UWATimeline.prototype.dayTickMarks = function () {
  $('span.irs-grid-pol').remove();
  $('span.irs-grid-text').remove(); // remove default values
  $('span.irs-from').css("visibility: hidden");
  $('span.irs-to').css("visibility: hidden");
  
  // add start and end time
  this.startEndDateLabel();

  // add day tickmarks
  for (var i = 0; i < this.tickMarkDays.length; i++) {
    positionPercent = this.calcPercentage (this.tickMarkDays[i]["timeStamp"], "tickMarkArray");
  
    tickLabel = this.tickMarkDays[i]["date"];
   
    $('.irs-grid').append('<span class="irs-grid-pol js-grid-label-' + i + '" style="left:'+ positionPercent +'%"></span>'); 
    $('.irs-grid').append('<span class="irs-grid-text js-grid-text6-' + i + '" style="left:' + positionPercent + '%">' + tickLabel + '</span>')
   
    var grid_text = '.js-grid-text6-' + i +'';
    $(grid_text).css("margin-left","-12px");
  }  

}; //End: dayTickMarks()

UWATimeline.prototype.zoomIn = function () {
  var minT = parseInt(this.getMinT());
  var maxT = parseInt(this.getMaxT());
  var sliderPosition = $('.slider').position().left,
      sliderPosTS = this.getSliderTimeStamp(sliderPosition);
  console.log("sliderPosTS: " + sliderPosTS)
  if (this.animState == true) {
    inst = this.getInstance();
    inst.stopAnimation();
  } 

  var durationTL = maxT - minT,
      centerTime = (Math.ceil(durationTL / 2) + minT),
      sideOffset = durationTL * 0.5 * 0.5;

  minT = centerTime - sideOffset;
  maxT = centerTime + sideOffset;

  var newDuration = maxT - minT;
  newDuration = (newDuration / 3600)

  if (newDuration < 2) {
    console.log("less than 4")
    return;
  } 

  else {

    if (newDuration <= 6) {
      this.setTickMarks("hours");
    } 
    else if (newDuration > 6 && newDuration <= 24) {
      this.setTickMarks("6hours");
    }
    else if (newDuration > 24) {
      this.setTickMarks("days");
    }/**/

    this.setMinT(minT);
    this.setMaxT(maxT);

    this.checkTimeVal();
    this.updateTime();
    this.addSlider();
    this.dragTLSlider();

    sliderPos = this.timeToPixels(this.prevSliderTS);
    
    sliderPosTS = this.getSliderTimeStamp(sliderPosition);
    sliderNewPos = this.timeToPixels(sliderPosTS)
  
    $('.slider').css("left", sliderPos );
    console.log(sliderPos)
   
    this.TLSliderTimeToPixels();
    this.addTLSliderLabel(); 
    
    if (this.depArrStatus == true) { // departure and arrival time present
     this.addDepArrIcons();
    }
    this.checkSliderIconType(); 

     
    if (sliderPosTS < this.getMinT()) {
      console.log("kwani ni hapa?")
      $('.slider').hide();
      $('#timeTooltip').hide();
    }
    else if (sliderPosTS> this.getMaxT()) {
       console.log("ama ni hapa?")
      $('.slider').hide();
      $('#timeTooltip').hide();
    }
  } //End: else
}; //End: zoomIn()

UWATimeline.prototype.zoomOut = function() {
  this.minT = parseInt(this.getMinT());
  this.maxT = parseInt(this.getMaxT());
  _that = this;

  if (this.animState == true) {
    inst = this.getInstance();
    inst.stopAnimation();
   
  }

  var durationTL = this.maxT - this.minT,
      centerTime = (Math.ceil(durationTL / 2) + this.minT),
      zoomOutVal = durationTL * 2,
      sideOffset = zoomOutVal / 2,
      min = this.minT - sideOffset,
      max = this.maxT + sideOffset,
      newDuration = max - min;
      newDuration = (newDuration / 3600);
    console.log(newDuration)
  if (newDuration <= 6) {
    this.setTickMarks("hours");
  } 
  else if (newDuration > 6 && newDuration <= 24) {
    this.setTickMarks("6hours");
  }
  else if (newDuration > 24) {
    this.setTickMarks("days");
  }    

  if (newDuration > (768)) { // greater than 28 days
    newDuration = 768;
    return;
  }

  this.minT = min;
  this.maxT = max;

  this.checkTimeVal();
  this.updateTime();
  this.addSlider()
     

  this.dragTLSlider();
    
  if (this.animState == true) {
  /* $(".slider").stopAnimation();
    var sliderPosition= $(".slider").position().left; 
    this.TLSliderTimeToPixels();
    this.addTLSliderLabel();
    this.addStationaryLayer();*/
 $('.slider').css("left", $('.from').position().left);
  } 
  else {
    this.addSlider()
    
    $('.slider').css("left", $('.from').position().left);
    this.dragTLSlider();
    this.TLSliderTimeToPixels();
    this.addTLSliderLabel();
  }

  if (this.depArrStatus == true) { // departure and arrival time present
    this.addDepArrIcons();
  }

  this.checkSliderIconType(); 

  console.log(durationTL)
  console.log("centerTime: " + centerTime);
    console.log("sideOffset: " + sideOffset);

}; //End: zoomOut()

UWATimeline.prototype.setMaxTS = function(maxTS) {
  this.maxTimestamp = maxTS
}
UWATimeline.prototype.getMaxTS = function() {
  return this.maxTimestamp;
}
UWATimeline.prototype.setMinTS = function(minTS) {
  this.minTimestamp = minTS; 
}
UWATimeline.prototype.getMinTS = function() {
  return this.minTimestamp;
}

//sets left bracket draggable to -12hrs

UWATimeline.prototype.minBracketLimit = function() {

  from_min = this.getCurrentTime() - (20 * 3600);
  return from_min
} //End: minBracketLimit()

UWATimeline.prototype.maxBracketLimit = function() {
  if (!this.getMaxTS()) {
 
    var currentTimeOffset, to_max;
    var currentTime = this.getCurrentTime(),
        startOfHour = moment.unix(currentTime).startOf("hour").format("X");
       
    if (currentTime > startOfHour) { currentTimeOffset = startOfHour; }

    max_to = parseInt(currentTimeOffset ? currentTimeOffset : currentTime) + (72 * 3600);
  } else {
  max_to = this.getMaxTS();
}
    
  //console.log(max_to)
  return max_to;
   
}; //End: maxBracketLimit() 

UWATimeline.prototype.getValidTime = function (animObj) {
  var _that = this;
  var yql_url = params.yqlUrl;
  var url, tilesize, optObj;

  var wxHost = UWAMenu.prototype.getParameters("wxHost");
  var wxTileHost = UWAMenu.prototype.getParameters("wxTileHost");
 
  if (this.layerTSArray.length > 0) {
    this.layerTSArray ={};
    this.fullImgArray = [];
    this.layerArray = [];
  }
  
  this.layerArray = animObj;
  this.validArray = [];
  
  this.selectedLayers = JSON.parse(sessionStorage.selectedLayers);

  if (this.animState == true) { 
    // prepare selected layer(s) for animation while animation running
    this.checkSelectedLayers ();
  }

  if (this.loadedLayers.length > 0) { //check if layer is already loaded
    for (var k = 0; k < this.loadedLayers.length; k++) {
      if (this.loadedLayers[k].optObj.prodName == this.layerArray.prodName) {
        console.log(("Layers already exist in memory").toUpperCase());
        if (this.layerArray.type && this.layerArray.type == "KML") {
          console.log("KML loading again!!!")
          this.addKMLStationaryLayer();
        }
        else { // if not KML
          if (this.layerArray.prodName == 'pireps') {
            this.pirepSelected = true
            this.loadPIREPMarkers();
            return;
          }
          this.addStationaryLayer();
        }
        return;
      }
    }
  }
  
    switch (this.layerArray.grpName) {
      case "model" :
      // url = "https://192.168.188.15/api/tile/getvalidtimes?product="+ this.layerArray['prodName'] +"&fmt=json"; 
        url = wxTileHost + "/api/tile/getvalidtimes?product="+ this.layerArray['prodName'] +"&fmt=json";
        // url = "https://wxtiles-dev.universalweather.net/api/tile/getvalidtimes?product="+ this.layerArray['prodName'] +"&fmt=json";
      break;
      case "sigwx" :
        if(this.layerArray.prodName == "none") { return; }
        url = wxTileHost + "/api/tile/getvalidtimes?product="+ this.layerArray['prodName'] +"&fmt=json";
      break;
      case "WDT" :
      //url = https://wxtiles.universalweather.com/api/tile/gettimestamp?product=compradarcontours&fmt=json
        url = wxTileHost + '/api/tile/getvalidtimes?product=' + this.layerArray['prodName'] + '&fmt=json';
      break;
      case "InternationalSigmets" :
       url = wxHost + '/api/gfs/getvalidtimes?product=' + this.layerArray['grpName'] + '&hazardType=' + this.layerArray['hazard'] + '&fmt=json';
      break;
      case "Airsigmets" :
       url = wxHost + '/api/gfs/getvalidtimes?product=' + this.layerArray['grpName'] + '&hazardType=' + this.layerArray['hazard'] + '&fmt=json';
      break;
      case "AirsigmetsDB" :
        url = wxHost + '/api/gfs/getvalidtimes?product=' + this.layerArray['grpName'] + '&hazardType=' + this.layerArray['hazard'] + '&airsigmetType=airmet&fmt=json';
      break;
      case "pireps" :
        url = wxHost + '/api/gfs/pirepdensity?fmt=json';
        this.pirepSelected = true;
      break;  
    }

    this.initialOMTCreate = true;

    $.ajax({
      url: yql_url,
      data: {
        q: "SELECT * FROM json WHERE url = '" + url + "'",
        format: "json",
        jsonCompat: "new"
      },

      error: function(jqXHR, textStatus, errorThrown) {
        console.log("error! " + textStatus + ", " + errorThrown);
      },
    
      success: function(data) {
        var validTime, finalValidTime = [];
        console.log(data)

        if(data.query.results.json["key_values"]) {
          validTime = data.query.results.json["key_values"];
        }
        else if(data.query.results.json["compradarcontours"]) {
          validTime = data.query.results.json["compradarcontours"];
        }
        else if(data.query.results.json["globalirgrid"]) {
          validTime = data.query.results.json["globalirgrid"];
        }
        else if(data.query.results.json.json) {
          validTime = data.query.results.json.json;
          if (_that.layerArray.grpName = 'pireps') {
            _that.PIREPData = validTime;
           
           _that.populatePIREPMarkerArray();
           
            _that.loadedLayers.push({ "validTime": validTime, "optObj": animObj });
            _that.layerCache(validTime, animObj.prodName);
            return;
          }
        }

        // Edited by: Lakmal
        // Get only the last 4 valid times for Preliminary 
        if (animObj.prodName == "preliminary_symbols_tile")
        {
            var noOfValidTimes = validTime.length;
            var indexToCount = noOfValidTimes - 4;
            for(i=indexToCount; i <noOfValidTimes;i++)
            {
              finalValidTime.push(validTime[i]);
            }
        }
        else
        {
          finalValidTime = validTime;
        }

        if (finalValidTime.length > 0) {
          _that.layerCache(finalValidTime, animObj.prodName);
          _that.arrangeResult(finalValidTime)
          _that.loadedLayers.push({ "validTime": finalValidTime, "optObj": animObj });
        }
      }
    
    });

}; //End: getValidTime()

UWATimeline.prototype.layerCache = function (validTime, prodName) {
  tsStore.push({"VT" : validTime, "product" : prodName});
  
};

UWATimeline.prototype.arrangeResult = function(validTime, callback) {
  _that = this;
  if (this.layerArray.type && this.layerArray.type == "KML") {
    
    this.addKMLOverlayInfo(validTime, this.layerArray);
  } 
  else { // tile based layers

    var optObj = this.layerArray;
    var imgOptions = this.imageLayerOptions(optObj);
    
    var sliderPosition= $(".slider").position().left; 
    sliderTSVal = parseInt(this.getSliderTimeStamp(sliderPosition));
    
    for (var i = 0; i < validTime.length; i++) {
      timestamp = validTime[i];
      valid = this.checkImgTsValidity(timestamp, optObj, sliderTSVal)

      if (valid !== null) {
        this.firstStationaryTS = valid;
        
        this.imageList(timestamp, optObj, imgOptions, i);
    
        if (mainMap.overlayMapTypes.getAt(this.setAtIndex) !== undefined) {
          
          mainMap.overlayMapTypes.getAt(this.setAtIndex).setOpacity(0.70);
          
          if (optObj.grpName == 'model') {

            // Check whether the only one model layer loaded
            var singleModelLayer = this.selectedModelLayers();
            
            if (singleModelLayer == true) {
              this.addModelTimestamp(valid, optObj.prodName);
            }
            else if (singleModelLayer == false) {
              this.removeModelTimestamp();
            }
          }
        }
        break;
      }
    }
  
    _that.imageOverlays(validTime, _that.layerArray);
  
  }
};

UWATimeline.prototype.imageLayerOptions = function (optObj) {
    var imgOptions;
      if (optObj.grpName == "model") {
      imgOptions = layers.model;
    } 
    else if(optObj.grpName == "sigwx") {
      imgOptions = layers.sigWx;
    }

    else if(optObj.grpName == "WDT") {
      if(optObj.prodName == "globalirgrid") {
        imgOptions = layers.WDT.globalirgrid;
      }
      else if (optObj.prodName == "compradarcontours") {
        imgOptions = layers.WDT.compradarcontours;
      }
    }

    return imgOptions;
};

UWATimeline.prototype.setOptObj = function(optObj) {
  this.optObj = optObj;
}

UWATimeline.prototype.getOptObj = function() {
  return this.optObj;
}

UWATimeline.prototype.imageOverlays = function (validTime, optObj) {
  var imgTimestamps, imgOptions;
  var imgTSArray = [];
  var imgOverlaysArray = [];
  var tempArr = [];
  _that = this;

  if (this.fullImgArray.length > 0 ) {
    this.fullImgArray = [];
  }

  for (var x = 0; x < _that.completeImgArray.length; x++) {
    len =  _that.completeImgArray[x]
    
    for (var y = 0; y < len; y++) {

      if (_that.completeImgArray[x][y].optObj.prodName == optObj.prodName) {
      console.log(_that.completeImgArray[x][y].optObj.prodName) 
       _that.completeImgArray[x];
      }
    }

  }
 // console.log(this.completeImgArray)
 // imgTimestamps = this.rangeTimestamps(validTime, optObj);
  imgTimestamps = validTime
  console.log(imgTimestamps)

  if (optObj.grpName == "model") {
    imgOptions = layers.model;

  } 
  else if(optObj.grpName == "sigwx") {
    imgOptions = layers.sigWx;
  }

  else if(optObj.grpName == "WDT") {
    if(optObj.prodName == "globalirgrid") {
      imgOptions = layers.WDT.globalirgrid;
    }
    else if (optObj.prodName == "compradarcontours") {
      imgOptions = layers.WDT.compradarcontours;
    }
  }
 
  imgTSArray.push({"imgTS" : imgTimestamps, "optObj": optObj, "imgOptions" : imgOptions});

  this.imgTSArray = imgTSArray;

  this.imgTSArr.push({"imgTS" : imgTimestamps, "optObj": optObj, "imgOptions" : imgOptions});

  for (var y = 0; y < imgTSArray.length; y++) {
    this.imgLengthArray.push(imgTSArray[y].length);
    len = imgTSArray[y].imgTS.length;
    
    for (var z = 0; z < len; z++) {
      this.imageList(imgTSArray[y].imgTS[z], imgTSArray[y].optObj, imgTSArray[y].imgOptions, z);
    }

   
    this.fullImgArray.push(this.imgOArray)
    this.imgOArray = [];
  
  }

  var tuples = [];
  obj =this.fullImgArray[0]
  
  for (var key in obj) { 
    tuples.push([key, obj[key]]) 
  }

  tuples.sort(function(a, b) {
      a = a[1].index;
      b = b[1].index;

      return a < b ? -1 : (a > b ? 1 : 0);
  });

  this.fullImgArray = [];
  
  for (var i = 0; i < tuples.length; i++) {
    var key = tuples[i][0];
    var value = tuples[i][1];
    if (tuples[i+1])
      var value2 = tuples[i+1][1]

    tempArr.push(value);
  }

  for (var k = 0; k < tempArr.length; k++) {
    var value = tempArr[k].index;
    if (tempArr[k+1])
      var value2 = tempArr[k+1].index

    if (value == value2) {
      tempArr.splice(k+1, 1);
      break;
    }
  }
  this.fullImgArray.push(tempArr)

  //console.log(this.fullImgArray)


  //this.completeImgArray = []; //resets completeImgArray
  var tempArray = [];
  
  for (var a = 0; a < this.fullImgArray.length; a++) {
   // console.log(this.imgTSArray)
    optObj = this.imgTSArray[a].optObj
    // c = {"img" : this.fullImgArray[a], "optObj" : optObj ,"anim" : false}
    //  tempArray.push(c);
    
    for (var b = 0; b < this.fullImgArray[a].length; b++) {
      
      c = {"img" : this.fullImgArray[a][b], "optObj" : optObj ,"anim" : false}
      tempArray.push(c);
    }
    if (tempArray.length !== 0) { // images that fall in range
      // if images (prodName) already exists in completeArray, remove 
      //from completeArray & overlayMapType (possibly another function)

      this.completeImgArray.push(tempArray);
       
    }
    
    tempArray = [];
  }
    
 // console.log(mainMap.overlayMapTypes)
 // console.log(this.completeImgArray)
  this.addStationaryLayer();
      
} //End: imageOverlays()


UWATimeline.prototype.rangeTimestamps = function(validTime, optObj) {
  var timestamps = [];
  
  this.from = this.getFrom();
  this.to = this.getTo();
  var prevEnd, lyrInterval;

  lyrInterval = this.getTimeInterval(optObj.grpName, optObj.prodName);

  for (var i = 0; i < validTime.length; i++) {
    nxt = i + 1;
    prv = i - 1;
    
    validNext = validTime[nxt] ? validTime[nxt] : this.getTo();
    validPrev = validTime[prv] ? validTime[prv] : this.getFrom();

    validEnd =  (parseInt(validTime[i]) + lyrInterval);
     
    if (validTime[i] < this.getFrom() && validEnd > this.getFrom() && validEnd < validNext) {
      timestamps.push(validTime[i]);
    }
    if (validTime[i] < this.getTo() && validTime[i] >this.getFrom()) {
      timestamps.push(validTime[i]);
    } 
  }

  return timestamps;

} //End: rangeTimestamps()

UWATimeline.prototype.convertTimeFormat = function(validTime) {
  var timestamp = [];
 
  for (var i = 0; i < validTime.length; i++) {
    timestamp.push(moment(validTime[i], moment.ISO_8601).subtract(this.getZone(),"hours").add(3,"hours").format("X"));
  }   
  
  return timestamp;
} //End: convertTimeFormat()

UWATimeline.prototype.convertTimeToEpoch = function (date, time) {
  var ISOTimeVal = (date + "T" + time);
  var ts = moment.utc(ISOTimeVal).format("X");

  return ts;
};


UWATimeline.prototype.timeToPixels = function(timeVal) {
  var pixelVal = ($('.irs-grid').width() * (timeVal-this.minT)) / (this.maxT - this.minT);
  pixVal = $('.from').position().left;
  return pixelVal;
}

UWATimeline.prototype.setImgTimeStamps = function(imgTS) {
  this.imgTimestamps = imgTS;
}

UWATimeline.prototype.getImgTimeStamps = function() {
  return this.imgTimestamps;
}

UWATimeline.prototype.imageList = function (timestamp, optObj, imgOptions, indx) {
  _that = this;

  var timestamp = parseInt(timestamp)
  var index = (parseInt(optObj.id) + indx);
  this.setAtIndex = index;
  var wxTileHost = UWAMenu.prototype.getParameters("wxTileHost");

  prodTile = new google.maps.ImageMapType({
      
      getTileUrl: function(coord, zoom) {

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
  
        if (optObj["grpName"] == "model" || optObj["grpName"] == "sigwx") {

          layerURL = wxTileHost + '/api/tile/uwagraphics?product='+ optObj.prodName
                                + '&zoomLevel='+(zoom)+'&x='+(ncoord.x)+'&y='+(ncoord.y)
                                + '&validTime='+timestamp + '&ext=.png';
         
          if ( optObj["prodName"] == "turbulence_tile"
            || optObj["prodName"] == "vorticity_tile"
            || optObj["prodName"] == "wind_tile"
            || optObj["prodName"] == "icing_tile") {
            for (var x = 0; x < groups.length; x++) {
              for (var y = 0; y < groups[x].items.length; y++) {
                if(groups[x].items[y].setting && groups[x].items[y].setting.flightLevel) {
                  layerURL +="&flightLevel=" + _that.flightLevelVal;
                  break;
                }
              }
            }
          }
         
          return layerURL;
        }
        else if (optObj["grpName"] == "WDT") {
          return wxTileHost + '/api/tile/tilemapdata?product='+ optObj.prodName +'&zoomLevel='+(zoom)+'&x='+(ncoord.x)+'&y='+(ncoord.y)+'&image_time='+timestamp+'&ext=.png';
        }
      },

      tileSize: new google.maps.Size(imgOptions.tilesize, imgOptions.tilesize),
      minZoom: parseInt(imgOptions.minZoom),
      maxZoom: parseInt(imgOptions.maxZoom),
      opacity: 0.00,
      name : timestamp,
      isPng: true, 
      alt: optObj.prodName
    
    });
  
    if (this.initialOMTCreate == true) {
      mainMap.overlayMapTypes.setAt(index, prodTile);
      this.populatedIndex = index
      this.initialOMTCreate = false;
    } 
 
    if (this.populatedIndex !== index) {
      mainMap.overlayMapTypes.setAt(index, prodTile);

    }
    this.imgOArray.push({"tile" : prodTile, "index" : index, ts: timestamp})
    

  }; // [End: imageList()]

/* TimeLine Slider Functions */

UWATimeline.prototype.sliderPrevPostion = function () {
  this.sliderPrevPos = $('.slider').position().left;
};

UWATimeline.prototype.getSliderTimeStamp = function (sliderPosition) {
  var TLWidth = $('.irs-grid').width();
  var timeCalc = (sliderPosition * (this.getMaxT() - this.getMinT())) / TLWidth;
  var sliderTS = parseInt(this.getMinT()) + parseInt(timeCalc);

  this.prevSliderTS = sliderTS;
  this.sliderPrevPos = sliderPosition;
  
  return sliderTS;
};

UWATimeline.prototype.TLSliderTimeToPixels = function () {
  var TLWidth = $('.irs-grid').width();
  var pixelCalc = ((this.prevSliderTS - this.getMinT()) * TLWidth) / (this.getMaxT() - this.getMinT());

  $('.slider').css('left', pixelCalc);
};

UWATimeline.prototype.addTLSliderLabel = function () {
  $('.irs').eq(0).append($('<div id="timeTooltip"></div>'));
  var sliderPos = $('.slider').position().left;
  $('#timeTooltip').css("left", sliderPos);
  this.TLSliderLabelTime();
};

UWATimeline.prototype.TLSliderLabelTime = function () {
  var sliderPos = $('.slider').position().left;
  var sliderTS = this.getSliderTimeStamp(sliderPos);

  var lblValue = moment.unix(sliderTS).utc().add(this.getZone(), "hours").format("MM/DD HH:mm");
    
  $('#timeTooltip').html(lblValue);
};

UWATimeline.prototype.moveFLSliderLabel = function (sliderPos) {
  $('#timeTooltip').css('left', sliderPos);
};

/*** Adding KML Layers  ***/

UWATimeline.prototype.addKMLOverlayInfo = function (validTime, optObj) {
  var imgTimeStamps = [];
  imgTimeStamps =  validTime;
  var hazardType = optObj.hazard;
  var grpName = optObj.grpName;
  var id = optObj.id;
  len = imgTimeStamps.length;
  this.KMLFullArray = [];
  
  for (var x = 0; x < len; x++) {
    ts = imgTimeStamps[x];
    //if (ts) { // if timestamps available
    this.addKMLWeatherLayerObj(ts, grpName, hazardType, id, x);
   // }
  }
  this.KMLCompleteArray.push(this.KMLFullArray); 
  console.log(this.KMLCompleteArray)
  this.addKMLStationaryLayer()
 
};

UWATimeline.prototype.addKMLWeatherLayerObj = function (ts, grpName, hazardType, id, counter) {
  var index = parseInt(id) + counter;
  var startTime = ts.StartTime;
  _that = this;

  var wxHost = UWAMenu.prototype.getParameters("wxHost");

  if (grpName == "InternationalSigmets") {
    console.log("startTime: " +ts.StartTime)
    weaLayer = new google.maps.KmlLayer({
      url: wxHost + '/api/gfs/'+grpName +'?hazardType='+ hazardType +'&fmt=kml'+'&startTime='+ startTime +'&endTime='+ ts.EndTime,
      preserveViewport: true

    });
  }
  
  else if (grpName == "Airsigmets") {
    url = wxHost + "/api/gfs/airmetvalidtimestamp?fmt=json";
    var yql_url = params.yqlUrl;
   
    $.ajax({
      url: yql_url,
      data: {
        q: "SELECT * FROM json WHERE url = '" + url + "'",
        format: "json",
        jsonCompat: "new"
      },

      error: function(jqXHR, textStatus, errorThrown) {
        console.log("error! " + textStatus + ", " + errorThrown);
      },
    
      success: function(data) {
        _that.airmetTS = data.query.results.json[0]
      }
    });

    weaLayer = new google.maps.KmlLayer({
      url: wxHost + '/api/gfs/airsigmets?airmetType='+ hazardType +'&timeStamp='+ this.airmetTS +'&startTime='+ ts.StartTime +'&endTime='+ ts.EndTime +'&fmt=kml',
      preserveViewport: true
    });
  } // End: Airsigmets elseif
  
  else if (grpName == "AirsigmetsDB") {
    var airsigmetType = ["airmet","sigmet","outlook"];

    for (var x = 0; x < airsigmetType.length; x++) {
      weaLayer = new google.maps.KmlLayer({
        url : wxHost + '/api/gfs/AirsigmetsDB?airsigmetType=' + airsigmetType[x] +'&hazardType='+ hazardType +'&startTime='+ ts.StartTime +'&endTime='+ ts.EndTime +'&fmt=kml',
        preserveViewport: true
      });
      
      this.KMLFullArray.push({ts: ts, img: weaLayer, prodName: hazardType, grpName: grpName, id: id, airsigmetType:airsigmetType[x],visible: false});
    }
    return;
  } // End: AirsigmetsDB elseif
 
  this.KMLFullArray.push({ts: ts, img: weaLayer, prodName: hazardType, grpName: grpName, id: id, visible: false});
};

UWATimeline.prototype.addKMLStationaryLayer = function () {
  var sliderPosition= $(".slider").position().left;
  var s = sessionStorage.getItem('selectedLayers');
  s = JSON.parse(s);
  this.selectedLayers = s;
  
  var sLayers = this.selectedLayers;
  var validTS, tS, sliderTSVal;
  var b = this.KMLCompleteArray;
  var optObj = this.layerArray;
  len = b.length;

  sliderTSVal = this.getSliderTimeStamp(sliderPosition);
 
  if (this.animState == false) {
    
    for (var j = 0; j < len; j++) {
      if (b[j] !== undefined) {
        len2 = b[j].length;
      } else {
        return;
      }
      
      for (var l = 0; l < len2; l++) { 
        ts = b[j][l].ts
        prodName = b[j][l].prodName
        kmlVisible = b[j][l].visible
        kmlLayer = b[j][l].img;
        
        validTS = this.checkKMLTsValidity(ts, optObj, sliderTSVal)
        
        if (validTS !== false) {
          len = sLayers.length;
        
          for (var m = 0;  m < len; m++) {
            if (sLayers[m].product == prodName) {
              if (kmlVisible == false) {
                kmlLayer.setMap(mainMap);
                this.KMLCompleteArray[j][l].visible = true;
                console.log("loadingKML")
                console.log(b[j][l].visible)

              }
              else {
               // console.log("TRUE TRUE")
               // kmlLayer.setMap(null);
                //this.KMLCompleteArray[j][l].visible = false;
              } 
            } 
          }
        //  console.log(b[j][l].visible)
        }
        else if (validTS == false) {
          console.log(kmlVisible + " kmlVisible") 
          if (kmlVisible == true) {
            
            kmlLayer.setMap(null);
            this.KMLCompleteArray[j][l].visible = false;
          }
        }
      }
    }
  }
};

UWATimeline.prototype.checkKMLTsValidity = function (ts, optObj, sliderTime) {
  validEnd = parseInt(ts.EndTime);
  validStart = parseInt(ts.StartTime);
  
  if (sliderTime >= validStart && sliderTime <= validEnd ) { // sliderTime >= validStart && 
    console.log(validStart + " - " + validEnd + " - " + sliderTime)
    return {
      startTime : validStart,
      endTime : validEnd
    };
  } 
  else if (sliderTime > validEnd) {
    console.log("NOT : " + validStart + " - " + validEnd)
    return false;
  }
  else if (sliderTime < validStart) {
    return false;
  }
  
};

UWATimeline.prototype.removeKMLStationaryLayers = function (layerInfo) {
  var a = this.KMLCompleteArray;
   
  for (var b = 0; b < a.length; b++) {
    c = a[b];
   
    for (var d = 0; d < c.length; d++) {
      if (c[d].prodName == layerInfo) {
        c[d].img.setMap(null);
        c[d].visible = false;
      }
    }
  }
};

UWATimeline.prototype.clearAllKMLLayers = function () {
  var KMLArr = this.KMLCompleteArray;
  for (var i = 0; i < KMLArr.length; i++) {
    if (KMLArr[i].visible == true) {
      KMLArr[i].img.setMap(null);
      //KMLArr[i].visible = false;
    }
  }
};

UWATimeline.prototype.removeLayerControl = function (prodName, id, grpName) {
  //Determine if layer is image tile or KML
  var ldLayers = this.loadedLayers;
  var len = ldLayers.length;
 
  for (var x = 0; x < len; x++) {
    len2 = ldLayers[x].length;
    layerProdName = ldLayers[x].optObj.prodName;
    type = ldLayers[x].optObj.type;
   // console.log(layerProdName + ' == ' + prodName);
   
    if (prodName == layerProdName) {
      
      if (type && type == 'KML') {
        this.removeKMLStationaryLayers(prodName);
        return;
      } 
      else { 
        if (layerProdName == "pireps") {
          this.removePIREPMarkers();
          this.pirepSelected = false;
        } else {
          if (this.animState == true) {
            this.checkSelectedLayers();
          }
          this.removeStationaryLayer(prodName, grpName);
        }  
      }
    }
  }

};

UWATimeline.prototype.addStationaryLayer = function () {

  var a  = this.completeImgArray;
  var s = sessionStorage.getItem('selectedLayers');
      s = JSON.parse(s);
      this.selectedLayers = s;
  var sLayers = this.selectedLayers;
  var validTS, tS, sliderTSVal;
  var sliderPosition= $(".slider").position().left; 
  
  sliderTSVal = parseInt(this.getSliderTimeStamp(sliderPosition));

  if (this.animState == false) {
    
    this.clearTileLayersOnMap();
   
    var lastTS, firstTS;

    for (var i = 0; i < a.length; i++) {
   
      for (var k = 0; k < a[i].length; k++) {
        optObj = a[i][k].optObj;

        tS = parseInt(a[i][k].img.tile.name);
       
        validTS = this.checkImgTsValidity(tS, optObj, sliderTSVal);
  
        if (validTS !== null) {
          len = sLayers.length;
                    
          if (this.prevTS !== validTS) {
            this.prevTS = validTS;
          }
          
          for (var j = 0;  j < len; j++) {
            if (sLayers[j].product == optObj.prodName) {

             
              if (validTS == this.firstStationaryTS) {
               //  console.log("this.firstStationaryTS: " + this.firstStationaryTS)
               // console.log("TS TS TS : " +a[i][k].img.ts)

              } 
                a[i][k].img.tile.setOpacity(0.70);
              
              if (optObj.grpName == 'model') {
                var singleModelLayer = this.selectedModelLayers();
                
                if (singleModelLayer == true) {
 console.log("singleModelLayer :" + singleModelLayer)
                  if ($('#modelTimeDiv') !== undefined) {
                    this.removeModelTimestamp();
                  }
                  
                  this.addModelTimestamp(validTS, optObj.prodName);
                }
                else if (singleModelLayer == false) {
                  this.removeModelTimestamp();
                }
              } 
            //}
            } 
          }
        }

      } 
    }

    if (this.imgTSArr && this.imgTSArr.length > 0) {
      var selectedModel = this.selectedModelLayers();

      if (selectedModel == true) {

        for (var x = 0; x < this.imgTSArr.length; x++)  {
          
          if (this.imgTSArr[x].optObj.grpName == 'model') {
            
            firstTS = parseInt(this.imgTSArr[x].imgTS[0]);
            lastTS = parseInt(parseInt(this.imgTSArr[x].imgTS[this.imgTSArr[x].imgTS.length - 1]) + (6 * 3600));
                       
            var sliderPosition= $(".slider").position().left; 
            sliderTSVal = parseInt(this.getSliderTimeStamp(sliderPosition));
            
            if (sliderTSVal < firstTS || sliderTSVal > lastTS) {
              this.removeModelTimestamp();
            }
            
            break; 
          }
        }
      }
    }
  }
}; //End: addStationaryLayer


UWATimeline.prototype.addSigWxLayer = function (optObj, sliderTSVal) {

  var a  = this.completeImgArray;
  var s = sessionStorage.getItem('selectedLayers');
      s = JSON.parse(s);
      this.selectedLayers = s;
  var sLayers = this.selectedLayers;
  var validTS, tS, sliderTSVal;
  var sliderPosition= $(".slider").position().left; 
  
  sliderTSVal = parseInt(this.getSliderTimeStamp(sliderPosition));

  if (this.animState == true) {
    
    this.clearTileLayersOnMap();
    
    for (var i = 0; i < a.length; i++) {
   
      for (var k = 0; k < a[i].length; k++) {
        optObj = a[i][k].optObj

        tS = parseInt(a[i][k].img.tile.name);
       
        validTS = this.checkImgTsValidity(tS, optObj, sliderTSVal);
  
        if (validTS !== null) {
          len = sLayers.length;

          for (var j = 0;  j < len; j++) {
            if (sLayers[j].product == optObj.prodName){
              console.log(optObj.prodName)
              a[i][k].img.tile.setOpacity(0.70);
              console.log(validTS)
            }   
          }
        }
      }
    }
  }
 
 this.loadStatus = true;
  
}; //End: addSigWxLayer


UWATimeline.prototype.checkImgTsValidity = function (timestamp, optObj, sliderTime) {
  var validEnd, nonValid;
  var lyrInterval = this.getTimeInterval(optObj.grpName, optObj.prodName),
      validEnd = parseInt(timestamp) + lyrInterval,
      imageTS = null;
  
  if (sliderTime >= timestamp && sliderTime <= validEnd) {
    imageTS = timestamp;
  } 
  
  return imageTS;   

}; //End: checkImgTsValidity

UWATimeline.prototype.selectedModelLayers = function () {
  // Check no of model layer selected
  var count = 0;
  s = sessionStorage.getItem('selectedLayers');
  s = JSON.parse(s);
  this.selectedLayers = s;
  sLen = this.selectedLayers.length;
  
  for(var i = 0; i < sLen; i++) {
    if (this.selectedLayers[i].grpName == 'model') {
     
      count++;
    }
  }
  
  if (count == 1) {
    return true;
  }
  else {
    return false;
  }
}; //End: selectedModelLayers()

UWATimeline.prototype.addModelTimestamp = function (validTS, name) {

   $('#' + mapCanvas).append("<div id='modelTimeDiv'></div>");

  if (name=="precip_tile" || name=="wind_tile" || name=="icing_tile" || name=="fog_tile") {
    name = name.slice(0, -5)
    if ($('#scaleDiv' ) !== undefined) {
      $('#' + mapCanvas).append("<div id='scaleDiv'></div>")
   
      if (name=="precip") {
        $('#modelTimeDiv').css('left', "76.5%");
        $('#scaleDiv').append("<div id='precipDiv'></div>");
        $('#scaleDiv').css({ "height": "350px", "top": "22%", "left": "84%" });
      }
      else if (name=="icing") {
        $('#modelTimeDiv').css('left', "77%");
        $('#scaleDiv').append("<div id='icingDiv'></div>");
        $('#scaleDiv').css({ "height": "133px", "top": "55%", "left": "83%" });
       
      }
      else if (name=="fog") {
         $('#modelTimeDiv').css('left', "78%");
        $('#scaleDiv').append("<div id='fogDiv'></div>");
        $('#scaleDiv').css({ "height": "133px", "top": "55%", "left": "83%" });
      }
      else if (name=="wind") {
        $('#modelTimeDiv').css('left', "77.5%");
      }
    }
  }
  else if (name=="convec_precip_tile" ) {
    $('#modelTimeDiv').css('left', "76%");
    name = "convec";
  }
  else if (name == "surface_contours_tile") {
    $('#modelTimeDiv').css('left', "76%");
    name = "sfc_cnt";
  }
  else if (name == "turbulence_tile") {
    $('#' + mapCanvas).append("<div id='scaleDiv'></div>");
    $('#modelTimeDiv').css('left', "78%");
    $('#scaleDiv').append("<div id='turbDiv'></div>");
    $('#scaleDiv').css({ "height": "133px", "top": "55%", "left": "83.5%" });
    
    name = "turb";
  }
  else if (name == "vorticity_tile") {
    $('#' + mapCanvas).append("<div id='scaleDiv'></div>");
    $('#modelTimeDiv').css('left', "78%");
    $('#scaleDiv').append("<div id='vortDiv'></div>");
    $('#scaleDiv').css({ "height": "133px", "top": "55%", "left": "83.5%" });
    
    name = "vort";
  }

  var tSText = ""
  var dateTimeZulu = (moment.unix(validTS).utc().format('DD MMM YY HH')) + 'Z';
 
  tSText= ("6-hr &lt"+ name +"&gt valid").toString();
  
  $('#modelTimeDiv').append("<span>" + tSText + " " + dateTimeZulu +"</span>").text();
 
};

UWATimeline.prototype.removeModelTimestamp = function () {
  $('#modelTimeDiv').remove();
  
  if ($('#scaleDiv') !== 'undefined') {
    $('#scaleDiv').remove();
  }/**/

};

UWATimeline.prototype.getTimeInterval = function (grpName, prodName) {
  
  if (grpName == "model") {
    lyrInterval = layers.model.layerDuration;
  }
  else if (grpName == "sigwx") {
    lyrInterval = layers.sigWx.layerDuration;
  } 
  else if (grpName == "WDT") {
    if (prodName == "globalirgrid") {
      lyrInterval = layers.WDT.globalirgrid.layerDuration;
    }
    else if (prodName == "compradarcontours") {
      lyrInterval = layers.WDT.compradarcontours.layerDuration;
    }
  }
 
  return lyrInterval;
}; //End: getTimeInterval();

UWATimeline.prototype.removeStationaryLayer = function (prodName, grpName) {
  var a = this.completeImgArray;
   
  for (var b = 0; b < a.length; b++) {
    c = a[b];
    
    for (var d = 0; d < c.length; d++) {
     
     if (c[d].optObj.prodName == prodName) {
      
      var opacity = c[d].img.tile.getOpacity(); // Not referencing proto (overlaymaptype)
        if(opacity !== 0) {
          c[d].img.tile.setOpacity(0.00);
         
          if (grpName == 'model') {
            var singleModelLayer = this.selectedModelLayers();
           
            if (singleModelLayer == true) {
              this.addStationaryLayer();
             // this.addModelTimestamp();
            }
            else if (singleModelLayer == false) {
              this.removeModelTimestamp();
            }
          }
        }
      }
    }
  }
 
}; //End: removeStationaryLayer()


UWATimeline.prototype.resetBrowserSize = function () {
  this.dragTLSlider();
}
UWATimeline.prototype.getPathObj = function () {
  return this.pathObj;
}

UWATimeline.prototype.dragTLSlider = function () {
  _that = this;
  var maxWidth = $('.irs-grid').width();
  var posLeft = $('.irs-grid').position().left;
 
  if (_that.pathObj) {
    _that.depPixel = parseInt(this.timeToPixels(_that.pathObj[0].departureTime));
    _that.arrPixel = parseInt(this.timeToPixels(_that.pathObj[_that.pathObj.length - 1].arrivalTime));
  }

  $( ".slider" ).draggable({
    axis: "x",
        
    drag: function( event, ui ) {
          
      if (ui.position.left < 0) {
        ui.position.left = 0;
      }

      else if (ui.position.left > maxWidth) {
        ui.position.left = maxWidth
      }

      else if (ui.position.left >= 0 || ui.position.left <= maxWidth) {
        _that.addStationaryLayer();
        _that.addKMLStationaryLayer();
        _that.TLSliderLabelTime();
        _that.moveFLSliderLabel(ui.position.left);
        
        if (_that.pirepSelected == true) {
          _that.loadPIREPMarkers();
        }
       
        if (_that.oms) {
          _that.oms.unspiderfy()
        } 

        if (_that.flightPathActive) {
          // DRAGGABLE ANIMATION

        }
 
      }
    }
  });

  $('.irs').eq(0).append('<div id="sliderClick"></div>').css("width", $('.irs').width());
  
  $('[id]').each(function () {
    $('[id="' + this.id + '"]:gt(0)').remove();
  });

  $('#sliderClick').on("click", function(event) {
  
    $('.slider').css('left', event.offsetX)
    $('#timeTooltip').css('left', $('.slider').position().left);
    
    _that.TLSliderLabelTime();
    _that.addStationaryLayer();
    _that.addKMLStationaryLayer();

    if (_that.pirepSelected == true) {
      _that.loadPIREPMarkers();
    }
   
    if (_that.flightPathActive) {
      

      //CLICKING ON TL SET FLIGHT POSITION

    }  

    if($('.slider').hide()) {
      $('.slider').show();
      $('#timeTooltip').show();
      $('#timeTooltip').css('left', $('.slider').position().left);
    }
    
  });

};

UWATimeline.prototype.checkSelectedLayers = function () {
  
  if (this.animState == true) {
    var selLayerArray = [];
    s = sessionStorage.getItem('selectedLayers');
    s = JSON.parse(s);
    this.selectedLayers = s;
    if (this.selectedLayers) {
      for (var j = 0; j < this.selectedLayers.length; j++) {
        selLayerArray.push(this.selectedLayers[j].product);
      }
    } else {
      return;
    }  
    var compLen = this.completeImgArray.length;
    for (var k = 0; k < compLen; k++) {
      
      for (var l = 0; l < this.completeImgArray[k].length; l++) {
        prod = this.completeImgArray[k][l].optObj.prodName;
        //console.log(prod)
        if ($.inArray(prod, selLayerArray) !== -1) {
          this.completeImgArray[k].anim = true;
        } 
        else {
          this.completeImgArray[k].anim = false;
        }
      }
    }
  }  
};

UWATimeline.prototype.sliderIconAnim = function() {
  _that = this;

  var imgTimestamps = [];
  var prevEnd, validNext, validPrev, lyrInterval, tsArray;
  var selLayerArray = [];

  tsArray = this.imgTSArr;

  s = sessionStorage.getItem('selectedLayers');
  s = JSON.parse(s);
  this.selectedLayers = s;

  if ($('.slider').draggable()) {
    $('.slider').draggable('disable');
  }

  if (this.selectedLayers) {
    for (var j = 0; j < this.selectedLayers.length; j++) {
      selLayerArray.push(this.selectedLayers[j].product);
    }
  } else {
    return;
  }  

  var compLen = this.completeImgArray.length;
  
  for (var k = 0; k < compLen; k++) {
    
    for (var l = 0; l < this.completeImgArray[k].length; l++) {
      prod = this.completeImgArray[k][l].optObj.prodName;
      
      if ($.inArray(prod, selLayerArray) !== -1) {
        this.completeImgArray[k].anim = true;
      } 
      else {
        this.completeImgArray[k].anim = false;
      }
    }
  }
 // console.log(this.completeImgArray)

  // Animation speed

  var sliderPosition= $(".slider").position().left;
  var sliderTSVal = parseInt(this.getSliderTimeStamp(sliderPosition));

  leftPos = this.timeToPixels(this.getFrom());
  rightLimit = this.timeToPixels(this.getTo());

  if (sliderPosition < leftPos || sliderPosition > rightLimit) {
    $('.slider').css("left", leftPos);
  }
  if (this.getTo() > this.getMaxT()) {
    rightLimit = this.timeToPixels(this.getMaxT());
  }
  if (this.getFrom() < this.getMinT()) {
    leftPos = this.timeToPixels(this.getMinT());
    if (sliderPosition < leftPos) {
      $('.slider').css("left", leftPos)
    }
  }

  this.animSpeedCalculator(sliderPosition, sliderTSVal);

  var myTime = (((rightLimit - leftPos) * 15000)/$('.irs-grid').width());
  var speed = Math.abs((rightLimit - leftPos) / 10000);  
  var g = 0;
  var k = 0; 
  var l = 0;
  var m = 0;
  var n = 0;

  var distance = Math.abs(rightLimit - leftPos);
  var max, min, timeOffset, result;
  
  max = _that.getTo();
  min = _that.getFrom();
  this.clearTileLayersOnMap();
  
  if (this.isPaused == false && this.defaultRange !== true) { 
   // $('.slider').css("left", $('.from').position().left ) 
  }
  if (_that.flightPathActive) {
    var pathObj = this.getPathObj();
    _that.depPixel = parseInt(this.timeToPixels(pathObj[0].departureTime));
    _that.arrPixel = parseInt(_that.timeToPixels(pathObj[pathObj.length - 1].arrivalTime));     
  }

  /* Model Layer number count */
  var selectedModel = this.selectedModelLayers();
  if (selectedModel == true) {
    //this.addStationaryLayer();
  } else {

  }

  $('.slider').animate({left:rightLimit}, {
      duration: _that.animationDuration,
      easing: 'linear',

      step: function (now) {
        
        timeOffset = ((now - leftPos)  * (max - min)) / distance;
            
        result = parseFloat(min) + parseFloat(timeOffset);
        result = result.toFixed(0);

        /* Flight Animation */
        if (_that.flightPathActive) {
          sliderPixel = $('.slider').position().left;
          sliderTime = _that.getSliderTimeStamp(sliderPixel);
          
          for (var i = 0; i < pathObj.length; i++) {

            this.depPixel = parseInt(_that.timeToPixels(pathObj[i].departureTime));
            this.arrPixel = parseInt(_that.timeToPixels(pathObj[i].arrivalTime));
            departTime = parseInt(pathObj[i].departureTime);
            arrivalTime = parseInt(pathObj[i].arrivalTime);
           // console.log(dTime + " -- " + aTime + " -- " + sliderTime);
            if (sliderTime >= departTime && sliderTime <= arrivalTime) {
              
              if (sliderPixel >= this.depPixel && sliderPixel <= this.arrPixel) {
                var path = _that.flightPath[i];
                path.setVisible(true);
                var pixelDiff = this.arrPixel - this.depPixel;
                var iconOffset = ((sliderPixel - this.depPixel) * 100) / pixelDiff;
                var icons = path.get('icons');
               
                icons[0].offset = iconOffset + "%";
                path.set('icons', icons);
               // _that.checkSliderIconType();
               _that.airplaneIcon();
              } 
            }
            else if (sliderTime > departTime && sliderTime > arrivalTime) {
              if ((i) < (pathObj.length)) {
                if (pathObj[i + 1] !== undefined) {
                  if (sliderTime >= parseInt(pathObj[i + 1].departureTime)) {
                   _that.flightPath[i].setVisible(false);
                  } 
                }
              }
              _that.checkSliderIconType();
            }
            else if (sliderTime < departTime && departTime !== parseInt(pathObj[0].departureTime)) {
              _that.flightPath[i].setVisible(false);
             //  _that.checkSliderIconType();
             
            }
            else if (sliderTime >= parseInt(pathObj[pathObj.length - 1].departureTime)) {
              console.log("THE OTHER SITUATIONS")
            }
          } // End loop
         
        } //End if (flightPathActive)
       
        /* End of Flight Animation logic */

        /* PIREP markers Animation */
        for (var x = 0; x < s.length; x++) {
          if (s[x].product == 'pireps') {
            _that.animatePIREPMarkers(result)
          }
        } /* End of PIREP markers Animation */

        cImgArr = _that.completeImgArray;
        cImgArrLen = cImgArr.length;
        
        for (var c = 0; c < cImgArrLen; c++) {
          imgTimestamps = tsArray[c].imgTS;
          lastTS = parseInt(imgTimestamps[imgTimestamps.length-1]);

          cImgArrLen2 = cImgArr[c].length

          for (var d = 0; d < cImgArrLen2; d++) {
            obj = cImgArr[c][d];
            optObj = obj.optObj;
           
            s = sessionStorage.getItem('selectedLayers');
            s = JSON.parse(s);
            _that.selectedLayers = s;

            for (var y = 0; y < _that.selectedLayers.length; y++) {
              if (_that.selectedLayers[y].product == optObj.prodName) {

                lyrInterval = _that.getTimeInterval(optObj.grpName, optObj.prodName);

                if (optObj.grpName == "model") {
                                 
                  nxt = g + 1;
                  prv = g - 1;
                                   
                  validNext = imgTimestamps[nxt] ? imgTimestamps[nxt] : lastTS;
                  validPrev = imgTimestamps[prv] ? imgTimestamps[prv] : min; 
                  validStrt = imgTimestamps[prv] ? imgTimestamps[prv] : min;
                  validEnd =  (parseInt(imgTimestamps[g]) + lyrInterval);/**/
                  lastTSEndTime = parseInt(lastTS) + lyrInterval;
                  validStart =  imgTimestamps[0];
                 
                }

              else if ( optObj.grpName == "sigwx") {
                  nxt = m + 1;
                  prv = m - 1;
                 
                  validNext4 = imgTimestamps[nxt] ? imgTimestamps[nxt] : max;
                  validPrev4 = imgTimestamps[prv] ? imgTimestamps[prv] : min; 
                  validStrt4 = imgTimestamps[prv] ? imgTimestamps[prv] : min;
                  validEnd4 =  (parseInt(imgTimestamps[m]) + lyrInterval);
                  _that.addSigWxLayer(optObj, result)

                }
             
                else if (optObj.prodName == "globalirgrid" ) {
                  nxt = k + 1;
                  prv = k - 1;
                  
                  validNext2 = imgTimestamps[nxt] ? imgTimestamps[nxt] : max;
                  validPrev2 = imgTimestamps[prv] ? imgTimestamps[prv] : min; 
                  validStrt2 = imgTimestamps[prv] ? imgTimestamps[prv] : min;
                  validEnd2 =  (parseInt(imgTimestamps[k]) + lyrInterval);
               
                }

                else if (optObj.prodName == "compradarcontours") {
                  nxt = l + 1;
                  prv = l - 1;
                  
                  validNext3 = imgTimestamps[nxt] ? imgTimestamps[nxt] : max;
                  validPrev3 = imgTimestamps[prv] ? imgTimestamps[prv] : min; 
                  validStrt3 = imgTimestamps[prv] ? imgTimestamps[prv] : min;
                  validEnd3 =  (parseInt(imgTimestamps[l]) + lyrInterval);
                } 

 
              if(optObj.grpName == "model") {
                              
               if (result > imgTimestamps[g] && result < validEnd) {
                 var selectedModel = _that.selectedModelLayers();  

                  for (var h = 0; h < cImgArr.length; h++) {
                    if(cImgArr[h][g] && cImgArr[h][g].optObj.grpName == "model") {
                   
                      if (selectedModel == true) {
                        if (cImgArr[h].anim == true) {
                          if ($('#modelTimeDiv') !== undefined) { _that.removeModelTimestamp(); }
                          _that.addModelTimestamp(parseInt(cImgArr[h][g].img.ts), cImgArr[h][g].optObj.prodName);
                        }
                      } 
                 
                      lyrInterval = _that.getTimeInterval(optObj.grpName, optObj.prodName);
                      lastLen = cImgArr[h].length - 1;
                      validStart = cImgArr[h]
                      lastTS = parseInt(cImgArr[h][lastLen].img.tile.name);
                      lastTSEndTime = lastTS + parseInt(lyrInterval);/**/
                                        
                      if (cImgArr[h].anim == true) {
                        
                        if (cImgArr[h][g] && cImgArr[h][g].anim == false) {
                          cImgArr[h][g].img.tile.setOpacity(0.70);
                          cImgArr[h][g].anim = true;
                          console.log("AA")
                        }
                      }
                    }
                  }
                } 
                
                else if (result >= lastTS && result <= lastTSEndTime) {
              
                  for (var h = 0; h < cImgArr.length; h++) {
                    if (cImgArr[h][g] && cImgArr[h][g].img) {
                      cImgArr[h][g].img.tile.setOpacity(0.00);
                    }
                  }
             
                  if (cImgArr[c].anim == true) {
                    if (cImgArr[c][g+1] && cImgArr[c][g+1].anim == false) {    
                      cImgArr[c][g+1].img.tile.setOpacity(0.70);
                      cImgArr[c][g+1].anim = true;
                    }
                  }
                }

                else if ( result >= lastTSEndTime) {
                  for (var h = 0; h < cImgArr.length; h++) {
                    if (cImgArr[h][g+1] && cImgArr[h][g+1].anim == true) {
                      cImgArr[h][g+1].img.tile.setOpacity(0.00);
                      cImgArr[h][g+1].anim = false;
                    }
                  }
                  if ($('#modelTimeDiv') !== undefined) { _that.removeModelTimestamp(); }
                }

                else if (result > validNext  && result > validEnd) {
                  console.log("EE")
                  for (var h = 0; h < cImgArr.length; h++) {
                    if (cImgArr[h][g] && cImgArr[h][g].img.tile.getOpacity() !== 0) {
                      cImgArr[h][g].img.tile.setOpacity(0.00);
                      cImgArr[h][g].anim = false;
                    }
                  }
                
                  g++; 
                } 

                else if (result <  validStart) {
                  if ($('#modelTimeDiv') !== undefined) { 
                    _that.removeModelTimestamp(); 
                  }
                }
                             
              } //End: Model Animation logic

              if (optObj.prodName == "globalirgrid") {
                if (result > imgTimestamps[k] && result < validNext2) {
                  if (cImgArr[c].anim == true) {
                    if (cImgArr[c][k] && cImgArr[c][k] && cImgArr[c][k].img.tile.getOpacity() == 0) {
                      cImgArr[c][k].img.tile.setOpacity(0.70);
                    }
                  }
                }

                else if (lastTS == imgTimestamps[k+1]) {
                  if (result > validEnd2) {
                    if (cImgArr[c][k] && cImgArr[c][k].img.tile.getOpacity() !== 0) {
                      cImgArr[c][k].img.tile.setOpacity(0.00);
                    } 
                  }
                }

                else if (result > validNext2  && result > validEnd2  ) {
                  cImgArr[c][k].img.tile.setOpacity(0.00);
                  k++; 
                }
                           
              } //End: globalirgrid Animation logic   

              if (optObj.prodName == "compradarcontours") {
                if (result > imgTimestamps[l] && result < validNext3) {
                  if (cImgArr[c].anim == true) {
                    if (cImgArr[c][l] && cImgArr[c][l]) {
                      cImgArr[c][l].img.tile.setOpacity(0.70);
                    }
                  }
                } 
                
                else if (lastTS == imgTimestamps[l+1]) {
                  if (result > validEnd3) {
                    if (cImgArr[c][l].img.tile.getOpacity() !== 0) {
                      cImgArr[c][l].img.tile.setOpacity(0.00);
                    } 
                  }
                }
                else if (result > validNext3  && result > validEnd3) {
                  cImgArr[c][l].img.tile.setOpacity(0.00);
                  l++; 
                }

              } //End: compradarcontours Animation logic

            } // if selected layer included
            }  //selectedLayers for loop
          }// end loop 1
        }// end loop 2

        this.prevSliderTS = result;
        resultText = moment.unix(result).utc().add(_that.getZone(), "hours").format("MM/DD HH:mm");
        $('#timeTooltip').html(resultText).css("left", now);
      },
      
      complete: function () { 
        $('.slider').css("left", $('.from').position().left ) 
        _that.clearTileLayersOnMap();
        _that.clearLayerAnimFlag();
        _that.sliderIconAnim();
      }

  }); // End: slider.animate()
      
} //End:sliderIconAnim

UWATimeline.prototype.clearLayerAnimFlag = function () {
  var cImgArray = this.completeImgArray;
  var len = cImgArray.length; 
 
  for (var a = 0; a < len; a++) {
    len2 = cImgArray[a].length;
    for (var b = 0; b <len2; b++) {
      cImgArray[a][b].anim = false;
    }
  }
};

/** Flight Path Logic **/

UWATimeline.prototype.createFlightPath = function () {
  _that = this;
  pathObj = _that.getPathObj();
  //console.log(pathObj)
  var icaoCodes = [];
  
  for (var g = 0; g < pathObj.length; g++) {
    icaoCodes.push(pathObj[g].depICAO);
    icaoCodes.push(pathObj[g].arrivalICAO);
  }
  
  var planeSymbol = {
    path: 'M362.985,430.724l-10.248,51.234l62.332,57.969l-3.293,26.145 l-71.345-23.599l-2.001,13.069l-2.057-13.529l-71.278,22.928l-5.762-23.984l64.097-59.271l-8.913-51.359l0.858-114.43 l-21.945-11.338l-189.358,88.76l-1.18-32.262l213.344-180.08l0.875-107.436l7.973-32.005l7.642-12.054l7.377-3.958l9.238,3.65 l6.367,14.925l7.369,30.363v106.375l211.592,182.082l-1.496,32.247l-188.479-90.61l-21.616,10.087l-0.094,115.684',
    scale: 0.058,
    strokeOpacity: 1,
    strokeColor: 'orange',
    strokeWeight: 1,
    fillColor: 'orange',
    fillOpacity: 1.0,

    anchor: new google.maps.Point(340, 300)
  };

  var dotSymbol = {
    path: "M 0,0 -1,-2 V -43 H 1 V -2 z M 1,-40 H 30 V -20 H 1 z",
    strokeOpacity: 1,
    strokeColor: '#00c7d7',
    fillColor: '#00c7d7',
    strokeWeight: 2,
    scale: 0.345,
    fillOpacity: 1.0,
    anchor: new google.maps.Point(50, 20)
  }

  var airportIcon1 = {
    url: "http://nathe.co.ke/universal/img/icons/airport1.png",
    scaledSize: new google.maps.Size(10, 10), // scaled size
    //origin: new google.maps.Point(0,0), // origin
    anchor: new google.maps.Point(3,4) // anchor
  }
  var airportIcon2 = {
    url: "http://nathe.co.ke/universal/img/icons/waypoint.png",
    scaledSize: new google.maps.Size(10, 10), // scaled size
    //origin: new google.maps.Point(0,0), // origin
   // anchor: new google.maps.Point(0,8) // anchor
  }

  var pathType;
  if (pathObj[0].pathType !== undefined) {
    pathType = pathObj[0].pathType;
    id = pathObj[0].id;
  }
  
  var fPWpnts = this.flightPlanWaypoints;
  var legPath = [];

  for (var j = 0; j < pathObj.length; j++) {
    departTS = parseInt(pathObj[j].departureTime);
    arrivalTS = parseInt(pathObj[j].arrivalTime);
    
    legPath.push(fPWpnts[0]); // departure object
    
    for (var k = 0; k < fPWpnts.length; k++) {
      
      if (fPWpnts[k].pointType == "waypoint") {

        wpTS = parseInt(fPWpnts[k].flightTimeEst);
        
        if (wpTS > departTS && wpTS < arrivalTS) {
         // console.log(departTS + " -- " + arrivalTS + " -- " + wpTS)
          legPath.push(fPWpnts[k]);
        }
      }
    }
    legPath.push(fPWpnts[fPWpnts.length - 1])
  }
  
  this.flightPathLegs.push(legPath);

  this.flightPathJoin = new google.maps.Polyline({
      path: _that.flightPlanWaypoints,
      strokeOpacity: 1.0,
      strokeColor: 'yellow',
      geodesic: true,
      zIndex: 9,
      map: mainMap,
      pathType: pathType,
      id: id,
      //name: _that.flightPlanWaypoints
    });
  
  
  var pathCoords = [];
    
  console.log(pathType)

  for (var x = 0; x < _that.flightPlanWaypoints.length; x++) {

    if (_that.flightPlanWaypoints[x + 1] !== undefined) {
      pathCoords.push(_that.flightPlanWaypoints[x]);
      pathCoords.push(_that.flightPlanWaypoints[x + 1]);
    }
    else {
     // console.log("No X+1 Available @ x = " + x);
      break;
    }

    depart = parseInt(pathCoords[0].flightTimeEst)
    arrive = parseInt(pathCoords[1].flightTimeEst)
    flightPath = new google.maps.Polyline({
      path: pathCoords,
      strokeOpacity: 1.0,
      strokeColor: 'blue',
      geodesic: true,
      zIndex: 10,
      icons: [{
        icon: planeSymbol,
        offset: '0'
      }],
      map: mainMap,
      pathType: pathType,
      id: id,
      depart: depart,
      arrive: arrive

    });
    
      flightPath.setVisible(false) 
      this.flightPath.push(flightPath);
      pathCoords = [];
  }
  /*for (var s = 0; s < _that.flightPathLegs.length; s++) {
         this.flightPath[s] = new google.maps.Polyline({
      path: _that.flightPathLegs[s],
      strokeOpacity: 1.0,
      strokeColor: 'blue',
      geodesic: true,
      zIndex: 10,
      icons: [{
        icon: planeSymbol,
        offset: '0'
      }],
      map: mainMap,
      pathType: pathType,
      id: id

    });
  }*/
/* console.log(pathObj)

console.log(this.flightPathJoin)
*/
console.log(legPath);
console.log(this.flightPath)
console.log(_that.flightPlanWaypoints)


  var iw = new google.maps.InfoWindow();
  var airportPoint, icaoCode;
  //console.log(this.flightPath)
  
  for (var i = 0; i < pathObj.length; i++) {
    airportPointDep = new google.maps.Marker({
      map: mainMap,
      position: new google.maps.LatLng(pathObj[i].latDeparture, pathObj[i].lngDeparture),
      icon: airportIcon1,
      visible: true,
      icao: pathObj[i].depICAO
    });

    airportPointArr = new google.maps.Marker({
      map: mainMap,
      position: new google.maps.LatLng(pathObj[i].latArrival, pathObj[i].lngArrival),
      icon: airportIcon1,
      visible: true,
      icao: pathObj[i].arrivalICAO
    });
    
    google.maps.event.addListener(airportPointDep,'mouseover', function() {
      iw.setContent(this.icao);
      iw.open(mainMap, this);
    });

    airportPointDep.addListener('mouseout', function() {
      iw.close();
    });

    if (i == (pathObj.length - 1)) { // final arrival point
      airportPointArr.addListener('mouseover', function() {
        iw.setContent(this.icao);
        iw.open(mainMap, this);
      });
      
      airportPointArr.addListener('mouseout', function() {
        iw.close();
      });
    }
    
    this.airportMarkers.push(airportPointDep)
    this.airportMarkers.push(airportPointArr) 
  }
  
  var fPWpnts = _that.flightPlanWaypoints,
      fPWLen = _that.flightPlanWaypoints.length;
  
  for (var k = 0; k < fPWLen; k++) {
    if (fPWpnts[k].name !== undefined) {
      waypointMarkers = new google.maps.Marker({
        map: mainMap,
        position: new google.maps.LatLng(fPWpnts[k].lat, fPWpnts[k].lng),
        icon: airportIcon2,
        visible: true,
        name: fPWpnts[k].name
      });
     }
   }

};

UWATimeline.prototype.addDepArrIcons = function () {
  if ($('.addDep')) { $('.addDep').remove(); }
  var departurePos, arrivalPos;

  // Departure
  for (var y = 0; y < this.pathObj.length; y++) {
    if (this.pathObj[y].departureTime >= this.getMinT() && this.pathObj[y].departureTime  <= this.getMaxT()) {
      departurePos = this.timeToPixels(this.pathObj[y].departureTime);
      $('.irs').eq(1).append('<span class="addDep"><img src="http://origin2.universalweather.net/api/weather/wxportal?imageName=D" /></span>');
      $('.addDep').eq(y).css("left", departurePos);
    }
    else if (this.pathObj[y].departureTime < this.getMinT() || this.pathObj[y].departureTime > this.getMaxT()) {
     // return;
    } 
  }

  //Arrival
  if ($('.addArrival')) { $('.addArrival').remove(); }

  for (var z = 0; z < this.pathObj.length; z++) {

    if (this.pathObj[z].arrivalTime >= this.getMinT() && this.pathObj[z].arrivalTime <= this.getMaxT()) {
      arrivalPos = this.timeToPixels(this.pathObj[z].arrivalTime);
      $('.irs').eq(1).append('<span class="addArrival"><img src="http://origin2.universalweather.net/api/weather/wxportal?imageName=A" /></span>');
      $('.addArrival').eq(z).css("left", arrivalPos);
    }

    else if (this.pathObj[z].arrivalTime < this.getMinT() || this.pathObj[z].arrivalTime > this.getMaxT()) {
      //return;
    }
  }

};

UWATimeline.prototype.depArrExtent = function () {
  if (this.flightPathActive == true) {
    pLen = this.pathObj.length
    this.minT = this.pathObj[0].departureTime;
    this.maxT = this.pathObj[pLen - 1].arrivalTime;

   // this.minT = this.depTime;
  //  this.maxT = this.arrTime;
    this.from = this.minT;
    this.to = this.maxT;

    var sliderPos = $('.slider').position().left;
    this.checkTimeVal();
    this.updateTime();
    this.addDepArrIcons();
    this.addSlider();
    this.dragTLSlider();
    
    $('.slider').css("left", sliderPos);
    this.checkSliderIconType();
    this.setAirplaneOffset();
    this.addStationaryLayer();
    this.addKMLStationaryLayer();
    this.addTLSliderLabel();
  //  this.dragTLSlider();

  } else {
    console.log("D-A else")
    return;
  }


};

UWATimeline.prototype.animateFlight = function(path,sliderPixel) {
  var pathObj = this.getPathObj();
  this.depPixel = parseInt(this.timeToPixels(this.pathObj[0].departureTime));
  this.arrPixel = parseInt(this.timeToPixels(this.pathObj[this.pathObj.length - 1].arrivalTime));
  
  var pixelDiff = this.arrPixel - this.depPixel;
  var iconOffset = ((sliderPixel - this.depPixel) * 100) / pixelDiff;
  var icons = path.get('icons');
  
  icons[0].offset = iconOffset + "%";
  path.set('icons', icons);

};

UWATimeline.prototype.flightMenuControl = function (flightObj) {  
 this.pathObj = flightObj;

// flightObj = flightObject;
// this.pathObj = flightObject;
//console.log(this.pathObj)
  this.depArrStatus = true;
  if (this.flightPath.length > 0) {
  /*  this.flightPath.setMap(null);
    this.arrivalPoint.setMap(null);
    this.departurePoint.setMap(null);
    $('.addDep').remove();
    $('.addArrival').remove();
    this.depTime = undefined;
    this.arrTime = undefined;
    this.depPixel = undefined;
    this.arrPixel = undefined;
    this.sliderDotIcon();*/
    
    for (var x = 0; x < this.flightPath.length; x++) {
      this.flightPath[x].setMap(null);
      $('.addDep').remove();
      $('.addArrival').remove();
      this.depTime = undefined;
      this.arrTime = undefined;
      this.depPixel = undefined;
      this.arrPixel = undefined;
      this.sliderDotIcon();
    }
    this.flightPathJoin.setMap(null);
   
    for (var y = 0; y < this.airportMarkers.length; y++) {
      this.airportMarkers[y].setMap(null);
    }
    
    this.airportMarkers = [];
    this.flightPath = [];
    this.flightPlanCoordinates = [];
   // return;
  }

  for (var i = 0; i < flightObj.length; i++) {
    this.depLat = parseFloat(flightObj[i].latDeparture);
    this.depLon = parseFloat(flightObj[i].lngDeparture);
    this.arrLat = parseFloat(flightObj[i].latArrival);
    this.arrLon = parseFloat(flightObj[i].lngArrival);
    this.depTime = parseInt(flightObj[i].departureTime);
    this.arrTime = parseInt(flightObj[i].arrivalTime);
    this.depICAO = flightObj[i].depICAO;
    this.arrivalICAO = flightObj[i].arrivalICAO

    
    this.flightPlanCoordinates.push({lat:this.depLat, lng:this.depLon}); 
    this.flightPlanCoordinates.push({lat:this.arrLat, lng:this.arrLon});/**/

        //Leg waypoints
    if (flightObj[i].waypoints && flightObj[i].waypoints.length > 0) { 
      wpLen = flightObj[i].waypoints.length;

      this.flightPlanWaypoints.push({lat:this.depLat, lng:this.depLon, flightTimeEst: this.depTime, pointType: "departure"});

      for (var j = 0; j < wpLen; j++) {
        //if (fli)
        wpLat = parseFloat(flightObj[i].waypoints[j].wplat);
        wpLng = parseFloat(flightObj[i].waypoints[j].wplon);
        wpName = flightObj[i].waypoints[j].waypointname;
        wpFlightTimeEst = flightObj[i].waypoints[j].flighttimedts // CONVERT TO TIMESTAMP
        wpNo = parseInt(flightObj[i].waypoints[j].waypointnum);
        this.flightPlanWaypoints.push({lat:wpLat, lng:wpLng, name: wpName, flightTimeEst: wpFlightTimeEst, wpNo: wpNo, pointType: "waypoint"});
      }

      this.flightPlanWaypoints.push({lat:this.arrLat, lng:this.arrLon, flightTimeEst: this.arrTime, pointType: "arrival"}); //add arrival
    }
    else {
      this.flightPlanWaypoints = this.flightPlanCoordinates;
    }
     
 
  //console.log(this.flightPlanWaypoints)

  this.createFlightPath();
  this.setAirplaneOffset();
  this.addDepArrIcons();
  this.flightPathActive = true;
    }
 
};

UWATimeline.prototype.setAirplaneOffset = function () {
  var sliderPixel = $('.slider').position().left,
      sliderTime = this.getSliderTimeStamp(sliderPixel),
      flightPath = this.flightPath,
      fPLen = this.flightPath.length;

  for (var i = 0; i < fPLen; i++) {
    departTime = parseInt(flightPath[i].depart);
    arrivalTime = parseInt(flightPath[i].arrive);
    this.depPixel = parseInt(this.timeToPixels(departTime));
    this.arrPixel = parseInt(this.timeToPixels(arrivalTime));

    if (sliderTime >= departTime && sliderTime <= arrivalTime) {
      var path = flightPath[i];
      path.setVisible(true)
      
      var pixelDiff = this.arrPixel - this.depPixel,
          iconOffset = ((sliderPixel - this.depPixel) * 100) / pixelDiff,
          icons = path.get('icons');
     
      icons[0].offset = iconOffset + "%";
      path.set('icons', icons);

      if (flightPath[i + 1] !== undefined) {
        depTimeNext = flightPath[i + 1].depart;
      } else {
        depTimeNext = null;
      }

      this.checkSliderIconType(departTime, arrivalTime, depTimeNext);

      console.log(departTime + " -*- " + arrivalTime + " -*- " + depTimeNext)
      console.log(flightPath)
    }

  }


 /* 
 for (var i = 0; i < this.pathObj.length; i++) {
    this.depPixel = parseInt(this.timeToPixels(this.pathObj[i].departureTime));
    this.arrPixel = parseInt(this.timeToPixels(this.pathObj[i].arrivalTime));
    dTime = parseInt(this.pathObj[i].departureTime);
    aTime = parseInt(this.pathObj[i].arrivalTime);
    
    if (sliderTime >= dTime && sliderTime <= aTime) {
      //console.log(dTime + " -- " + aTime + " -- " + sliderTime);
      if (sliderPixel >= this.depPixel && sliderPixel <= this.arrPixel) {
        var path = this.flightPath[i];
        path.setVisible(true);
        
        var pixelDiff = this.arrPixel - this.depPixel;
        var iconOffset = ((sliderPixel - this.depPixel) * 100) / pixelDiff;
        var icons = path.get('icons');
       
        icons[0].offset = iconOffset + "%";
        path.set('icons', icons);
        this.checkSliderIconType();
      } 


    } // if time end 
    else if (this.pathObj[i + 1] !== undefined) {
      if (sliderTime > aTime && sliderTime < this.pathObj[i + 1].departureTime) {
        _that.flightPath[i].setVisible(true);
        var icons = _that.flightPath[i].get('icons');
        icons[0].offset = 100 + "%";
        _that.flightPath[i].set('icons', icons);
        _that.airplaneIcon();
      }
    }

    else if (sliderTime > this.pathObj[this.pathObj.length - 1].departureTime && sliderTime > this.pathObj[this.pathObj.length - 1].arrivalTime) {
      _that.flightPath[i].setVisible(true);
      var icons = _that.flightPath[i].get('icons');
      icons[0].offset = 100 + "%";
      _that.flightPath[i].set('icons', icons);
      _that.sliderDotIcon();
    }

    else if (sliderTime < this.pathObj[0].departureTime && sliderTime < this.pathObj[0].arrivalTime) {
       _that.flightPath[0].setVisible(true);
      var icons = _that.flightPath[0].get('icons');
      icons[0].offset = 0 + "%";
      _that.flightPath[0].set('icons', icons);
      _that.sliderDotIcon();
    }

  } */
};

UWATimeline.prototype.stationaryFlightAnim = function () {
  pathObj = this.getPathObj();
  var sliderPixel = $('.slider').position().left;
  var sliderTime = this.getSliderTimeStamp(sliderPixel);

for (var x = 0; x < this.flightPath.length; x++) {
  this.depPixel = parseInt(this.timeToPixels(this.flightPath[x].depart));
  this.arrPixel = parseInt(this.timeToPixels(this.flightPath[x].arrive));
  departTime = parseInt(this.flightPath[x].depart);
  arrivalTime = parseInt(this.flightPath[x].arrive);

    //console.log(this.depPixel + ' <<>> ' + this.arrPixel)
    if (sliderTime >= departTime && sliderTime <= arrivalTime) {
      if (sliderPixel >= this.depPixel && sliderPixel <= this.arrPixel) {
        if (this.flightPath[x].getVisible() == false) {
          this.flightPath[x].setVisible(true);
        }
      
        path = this.flightPath[x];
         
        var sliderPixel =  $('.slider').position().left;
        var pixelDiff = this.arrPixel - this.depPixel;
        var iconOffset = ((sliderPixel - this.depPixel) * 100) / pixelDiff;

        var icons = path.get('icons');
        
        icons[0].offset = iconOffset + "%";
        path.set('icons', icons);
      }
    }
    else if (sliderTime > departTime && sliderTime > arrivalTime) {
      if ((x) < (pathObj.length - 1)) {
        if (sliderTime >= pathObj[x + 1].departureTime) {
          this.flightPath[x].setVisible(false);
          this.checkSliderIconType();
        }
      }
    }
  
else if (pathObj[x - 1] !== undefined) {
  if (departTime !== this.flightPath[0].depart && sliderTime > this.flightPath[x - 1].depart && sliderTime < arrivalTime) {

 this.flightPath[x].setVisible(false);
 this.flightPath[x - 1].setVisible(true);
    /*if (x > 0) {
      console.log("HAPA SASA")
      if (sliderTime >= pathObj[0].departureTime) {
        console.log("HAPA TENA")
        this.flightPath[x].setVisible(false);
      }
    }*/
    //this.flightPath[x].setVisible(false);
      console.log("NN")

  }
}

  else if (sliderTime < this.flightPath[0].depart) {
console.log("MM")
  }
  else if (sliderTime > this.flightPath[this.flightPath.length - 1].arrive) {
    var icons = _that.flightPath.get('icons');
    icons[0].offset = 100 + "%";
    this.flightPath[x].set('icons', icons);
    _that.sliderDotIcon();
    console.log("00")
  }
   else if (departTime == this.flightPath[0].depart) {//if (departTime == pathObj[0].departureTime && sliderTime > departTime) {
    console.log("HAHA RIU")
  }

}  
};

UWATimeline.prototype.checkSliderIconType = function (depTime, arrTime, depTimeNxt) {
  var sliderPos = $('.slider').position().left;
  var sliderTime = this.getSliderTimeStamp(sliderPos);
 //console.log("sliderTime: " + sliderTime + " this.depTime " + this.depTime + " arr: " + this.arrTime)

  if (sliderTime >= depTime && sliderTime <= arrTime) {
    this.airplaneIcon();
    console.log(depTimeNxt)
  }
  else if (sliderTime < depTime || sliderTime > arrTime) {
    this.sliderDotIcon();
  }
  else if (depTimeNxt !== null && sliderTime < depTimeNxt && sliderTime > arrTime) {
    console.log("hapo ndipo")
    this.sliderDotIcon();
  }
};

UWATimeline.prototype.airplaneIcon = function () {
  $('.slider').css("background","url('http://origin2.universalweather.net/api/weather/wxportal?imageName=airplane') no-repeat");
  $('.slider').css("height","40");
  $('.slider').css("width","45");
  $('.slider').css("background-position", "-8px 3px");

};

UWATimeline.prototype.sliderDotIcon = function () {
  $('.slider').css("background","url('http://origin2.universalweather.net/api/weather/wxportal?imageName=dot_animation3') no-repeat");
  $('.slider').css("height","30");
  $('.slider').css("width","30");
  $('.slider').css("background-position", "-4px 10px");

};

UWATimeline.prototype.removeFlightPath = function(fRObject) {
  pathType = fRObject.pathType;
  id = fRObject.id;


  if (this.flightPathActive) {
    for (var x = 0; x < this.flightPath.length; x++) {
      if (pathType == "trip") {
        if (id == this.flightPath[x].id) {
          this.flightPath[x].setMap(null);
        }
      }
      else if (pathType == "GC") {
        if (id == this.flightPath[x].id) {
          this.flightPath[x].setMap(null);
        }
      }

      
    }
    console.log(id  +" = " + this.flightPathJoin.id)
    if (id == this.flightPathJoin.id) {
      this.flightPathJoin.setMap(null);
     
      for (var y = 0; y < this.airportMarkers.length; y++) {
        this.airportMarkers[y].setMap(null);
      }

      $('.addDep').remove();
      $('.addArrival').remove();
      this.depTime = undefined;
      this.arrTime = undefined;
      this.depPixel = undefined;
      this.arrPixel = undefined;
      this.sliderDotIcon();
    }

   // 
    this.flightPathActive = false;
    

  }
};


/* PIREPs Logic */

UWATimeline.prototype.getPIREPSliderRange = function() {
  var sliderVal = sliderFLMap[this.prevIndex];
console.log(sliderVal)

   if (isNaN(sliderVal)) {
    this.topPIREPAlt  = parseInt(sliderFLMap[this.prevIndex + 1] + "00");
    this.lowerPIREPAlt = 0;
    this.loadPIREPMarkers();
    return;
  } 
  if (sliderVal == 530) {
    this.topPIREPAlt  = parseInt(sliderFLMap[this.prevIndex] + "00");
    this.lowerPIREPAlt = parseInt(sliderFLMap[this.prevIndex - 1] + "00");
    this.loadPIREPMarkers();
    return;
  }
  
  this.topPIREPAlt  = parseInt(sliderFLMap[this.prevIndex + 1] + "00");
  this.lowerPIREPAlt = parseInt(sliderFLMap[this.prevIndex - 1] + "00");

};

UWATimeline.prototype.populatePIREPMarkerArray = function() {
  var latLng, icon;
  var data = this.PIREPData;
  var infowindow = new google.maps.InfoWindow();

  this.oms = new OverlappingMarkerSpiderfier(mainMap,
        {markersWontMove: false, markersWontHide: false, keepSpiderfied: true,nearbyDistance:15,circleSpiralSwitchover :30});

  this.oms.addListener('spiderfy', function(markers) {
    infowindow.close();
  });


  for (var i = 0; i < data.length; i++) {
    altitudeFeet = parseInt(data[i].AltitudeFeet)
    latLng = new google.maps.LatLng(data[i].Latitude, data[i].Longitude);
    type = data[i].Type;
    intensity = data[i].Intensity;
    observationTime = data[i].ObservationTime;
    
    observeTime = observationTime;
    observationTime = observationTime.slice(0, -1);
    //obTime = this.convertTimeToEpoch(observationTime);
    var ts = moment.utc(observationTime).format("X");

    this.setPIREPIcons(intensity);
    var icon = {
      url: this.pirepIconURL, // url
      scaledSize: new google.maps.Size(15, 15), // scaled size
      origin: new google.maps.Point(0,0), // origin
      anchor: new google.maps.Point(0, 0) // anchor
    };
  
    var contentString = "<div>Pirep : " + data[i].Type + "<br\>" + 
      "Intensity : " + intensity + "<br\>" +
      "Altitude : " + altitudeFeet + " Feet <br\>" +  
      "Observation Time : " +  observeTime +
    "</div>";

    var marker = new google.maps.Marker({
      position: latLng,
      title: type.toString(),
      icon: icon,
      content: contentString
    });

    this.oms.addListener('click', function(marker, event) {
      infowindow.setContent(marker.content);
      infowindow.open(mainMap, marker);
    });

    this.PIREPMarkerArray.push({marker :marker, alt: altitudeFeet, obTime: ts, visible: false});
    this.oms.addMarker(marker)
  }

  google.maps.event.addListener(mainMap, "click", function(event) {
      infowindow.close();
  });
  
  this.loadPIREPMarkers();
};

UWATimeline.prototype.loadPIREPMarkers = function () {
  var pArray = this.PIREPMarkerArray;
  var len = pArray.length;
  var altitude;
 
  if (this.initPIREPLoad == true) {
    //this.getPIREPSliderRange(); 
    this.initPIREPLoad = false;
  }   

  if (!this.lowerPIREPAlt) {
    this.lowerPIREPAlt = 0;
  }
  
  for (var x = 0; x < len; x++) {
    altitude = pArray[x].alt;
    startTime = parseInt(pArray[x].obTime)
    endTime = parseInt(pArray[x].obTime) + layers.pireps.layerDuration;
    visible = pArray[x].visible;
    sliderPosition= $(".slider").position().left; 
    sliderTime = parseInt(this.getSliderTimeStamp(sliderPosition));
 
    if (sliderTime >= startTime && sliderTime <= endTime && pArray[x].visible == false) {
    //  if (altitude >= this.lowerPIREPAlt && altitude <= this.topPIREPAlt) {
        pArray[x].marker.setMap(mainMap);
        pArray[x].visible = true
    //  }
    }  
    else if (sliderTime < startTime || sliderTime > endTime){
      pArray[x].marker.setMap(null);
      pArray[x].visible = false;
    } 
    /*else if (altitude < this.lowerPIREPAlt || altitude > this.topPIREPAlt) {
      pArray[x].marker.setMap(null);
      pArray[x].visible = false;
    }*/

  }
};

UWATimeline.prototype.setPIREPIcons = function (intensity) {
  _that = this;
  if (type == "Turbulence") {
    switch (intensity) {
      case "MOD" :
        _that.pirepIconURL = "http://nathe.co.ke/universal/img/pirep/Moderate_pirep_turbulence.png";
      break;
      case "LGT-MOD" :
        _that.pirepIconURL = "http://nathe.co.ke/universal/img/pirep/Light-Moderate_pirep_turbulence.png";
        break;  
      case "EXTM" :
        _that.pirepIconURL = "http://nathe.co.ke/universal/img/pirep/Extreme_pirep_turbulence.png";
        break;  
      case "MOD-SEV" :
        _that.pirepIconURL = "http://nathe.co.ke/universal/img/pirep/Moderate-Severe_pirep_turbulence.png";  
        break;  
      case "SEV" :
        _that.pirepIconURL = "http://nathe.co.ke/universal/img/pirep/Severe_pirep_turbulence.png";
        break;  
      case "LLWS" :
        _that.pirepIconURL = "http://nathe.co.ke/universal/img/pirep/LLWS.png";
        break;
      case "LGT" :
        _that.pirepIconURL = "http://nathe.co.ke/universal/img/pirep/Light_pirep_turbulence.png";
        break;           
    }; 
  } 
 
  if (type == "Icing") {
    console.log("ICING ICONS")
    switch (intensity) {
      case "MOD" :
        _that.pirepIconURL = "http://nathe.co.ke/universal/img/pirep/Moderate_pirep_icing.png";
        break;  
      case "LGT-MOD" :
        _that.pirepIconURL = "http://nathe.co.ke/universal/img/pirep/Light-Moderate_pirep_icing.png";
        break; 
      case "MOD-SEV" :
        _that.pirepIconURL = "http://nathe.co.ke/universal/img/pirep/Moderate-Severe_pirep_icing.png";
        break;  
      case "SEV" :
        _that.pirepIconURL = "http://nathe.co.ke/universal/img/pirep/Severe_pirep_icing.png";
        break;
    };
  }
};

UWATimeline.prototype.animatePIREPMarkers = function (sliderTime) {
  var pArray = this.PIREPMarkerArray;
  var pLen = pArray.length;
  for (var n = 0; n < pLen; n++) {
    pStartTime = parseInt(pArray[n].obTime);
    pEndTime = parseInt(pArray[n].obTime) + layers.pireps.layerDuration;
    pVisible = pArray[n].visible;

    if (sliderTime >= pStartTime && sliderTime <= pEndTime && pArray[n].visible == false) {
      pArray[n].marker.setMap(mainMap);
      pArray[n].visible = true
    }

    else if (sliderTime < pStartTime || sliderTime > pEndTime) {
      pArray[n].marker.setMap(null);
      pArray[n].visible = false;
      
    } 
  }
};

UWATimeline.prototype.removePIREPMarkers = function () {
  var pArray = this.PIREPMarkerArray,
  len = pArray.length;
  for (var x = 0; x < len; x++) {
    pArray[x].marker.setMap(null);
  }

};

UWATimeline.prototype.getPIREPLatLng = function () {
  var latLng;
  var data = this.PIREPData;
  
  if (this.initPIREPLoad == true) {
   // this.getPIREPSliderRange(); 
    this.initPIREPLoad = false;
  }   


  for (var i = 0; i < data.length; i++) {
    altitudeFeet = parseInt(data[i].AltitudeFeet)
 
    //if (data[i].Type == "Turbulence") {
      if (altitudeFeet >= this.lowerPIREPAlt && altitudeFeet < this.topPIREPAlt) {
        console.log("IN HERE!!")
        latLng = new google.maps.LatLng(data[i].Latitude, data[i].Longitude);
        type = data[i].Type;
        intensity = data[i].Intensity;
        this.dataArray.push({latLng: latLng, type: type, intensity: intensity})

        this.createPIREPMarkers(latLng, type, altitudeFeet ,i)
      }
   // }
  }    
  //this.createHeatMap();      
};



UWATimeline.prototype.createHeatMap = function () {
  console.log("createHeatmap")
          var modArr = [], lgt_modArr = [], extmArr = [], sevArr = [], mod_sevArr = [],
              llwsArr = [], lgtArr = [];
          var modIArr = [], lgt_modIArr = [], mod_sevIArr = [], sevIArr = [];
                  
                  
           
          for (var x = 0; x < this.dataArray.length; x++) {
            intensity = this.dataArray[x].intensity;
            type = this.dataArray[x].type;
            
          if (type = "Turbulence") {
            switch (intensity) {
              case "MOD" :
                modArr.push(this.dataArray[x].latLng);
              break;
              case "LGT-MOD" :
                lgt_modArr.push(this.dataArray[x].latLng);
               // heatmap.set('gradient', gradients['"LGT-MOD"']);
                
                break;  
              case "EXTM" :
                 extmArr.push(this.dataArray[x].latLng);
                //heatmap.set('gradient', gradients['EXTM']);
                break;  
              case "MOD-SEV" :
                mod_sevArr.push(this.dataArray[x].latLng);
           
                //heatmap.set('gradient', gradients['"MOD-SEV"']);
                break;  
              case "SEV" :
                sevArr.push(this.dataArray[x].latLng)
                //heatmap.set('gradient', gradients['SEV']);
                break;  
              case "LLWS" :
                llwsArr.push(this.dataArray[x].latLng);

                //heatmap.set('gradient', gradients['LLWS']);
                break;
              case "LGT" :
                lgtArr.push(this.dataArray[x].latLng);  
              //  heatmap.set('gradient', gradients['LGT']);
                break;           

            }; 
          } 

          if (type = "Icing") {
            switch (intensity) {
                case "MOD" :
                console.log("A")
                  modIArr.push(this.dataArray[x].latLng);
                break;  
                case "LGT-MOD" :
                console.log("B")
                  lgt_modIArr.push(this.dataArray[x].latLng);
                break; 
                case "MOD-SEV" :
                console.log("C")
                  mod_sevIArr.push(this.dataArray[x].latLng);

                break;  
                case "SEV" :
                console.log("D")
                  sevIArr.push(this.dataArray[x].latLng);
                break;
              };
          }

        if (type = "Turbulence") {
          if (modArr.length > 0) {
            pointArray = new google.maps.MVCArray(modArr);
            heatmap = new google.maps.visualization.HeatmapLayer({
                  data: pointArray,
                  map: mainMap,
                  radius: 20
            });
            pointArray = [] ;
            heatmap.set('gradient', gradients['MOD']);
          }

          if (lgtArr.length > 0) {
            pointArray = new google.maps.MVCArray(lgtArr);
            heatmap = new google.maps.visualization.HeatmapLayer({
                  data: lgtArr,
                  map: mainMap,
                  radius: 20
            });
            pointArray = [] ;
            heatmap.set('gradient', gradients['LGT']);  
          }

          if (lgt_modArr.length > 0) {
            pointArray = new google.maps.MVCArray(lgt_modArr);
            heatmap = new google.maps.visualization.HeatmapLayer({
                  data: pointArray,
                  map: mainMap,
                  radius: 20
            });
            pointArray = [] ;
            heatmap.set('gradient', gradients['LGT-MOD']);  
          }

          if (lgtArr.length > 0) {
            heatmap = new google.maps.visualization.HeatmapLayer({
                  data: extmArr,
                  map: mainMap,
                  radius: 20
            });
            heatmap.set('gradient', gradients['EXTM']);  
          }        

          if (mod_sevArr.length > 0) {
            heatmap = new google.maps.visualization.HeatmapLayer({
                  data: pointArray,
                  map: mainMap,
                  radius: 20
            });
            heatmap.set('gradient', gradients['MOD-SEV']);  
          }

          if (sevArr.length > 0) {
            heatmap = new google.maps.visualization.HeatmapLayer({
                  data: sevArr,
                  map: mainMap,
                  radius: 20
            });
            heatmap.set('gradient', gradients['SEV']);  
          }
        
          if (llwsArr.length > 0) {
            heatmap = new google.maps.visualization.HeatmapLayer({
                data: llwsArr,
                map: mainMap,
                radius: 20
            });
            heatmap.set('gradient', gradients["LLWS"]);
          }
        }  

        if (type = "Icing") {
          if (lgt_modIArr.length > 0) {
            heatmap = new google.maps.visualization.HeatmapLayer({
                data: lgt_modIArr,
                map: mainMap,
                radius: 20
            });
            heatmap.set('gradient', gradients['LGT-MOD_I']);  
          }

          if (modIArr.length > 0) {
            heatmap = new google.maps.visualization.HeatmapLayer({
                data: modIArr,
                map: mainMap,
                radius: 20
            });
            heatmap.set('gradient', gradients['MOD_I']);  
          }
        
          if (mod_sevIArr.length > 0) {
            heatmap = new google.maps.visualization.HeatmapLayer({
                data: mod_sevIArr,
                map: mainMap,
                radius: 20
            });
            heatmap.set('gradient', gradients['MOD-SEV_I']);  
          }        

          if (sevIArr .length > 0) {
            heatmap = new google.maps.visualization.HeatmapLayer({
                data: mod_sevIArr,
                map: mainMap,
                radius: 20
            });
            heatmap.set('gradient', gradients['SEV_I']);  
          }  
        } // End if(Icing)

      }
    }; // End createHeatmap
   

UWATimeline.prototype.clearTileLayersOnMap = function () {
  for (var x = 0; x < mainMap.overlayMapTypes.length; x++) {
    if (mainMap.overlayMapTypes.getAt(x) !== undefined) {
      mainMap.overlayMapTypes.getAt(x).setOpacity(0.00);
    }
  }
};

UWATimeline.prototype.stopAnimation = function() {

  $('.slider').stop();
  $('.slider').draggable('enable');
  this.isPaused = true;
  this.animState = false;
  this.clearLayerAnimFlag();
  this.dragTLSlider();

};

UWATimeline.prototype.playAnimation = function() {
  if (this.animState == true) {
    return;
  }
  this.setInstance(this);
  this.sliderIconAnim();
  this.animState = true;
  this.isPaused = false;
  //this.removePIREPMarkers();
};

UWATimeline.prototype.setInstance = function(instance) {
  this.contextInstance = instance;
}

UWATimeline.prototype.getInstance = function() {
  return this.contextInstance;

}

UWATimeline.prototype.addSlider = function() {
  if ($('.slider')) {
    this.removeSlider();
  }
  $('.irs').eq(1).append('<span class="slider" ></span>');
  $('.slider').css('left', $('.from').position().left);
};

UWATimeline.prototype.removeSlider = function() {
  $('.slider').remove();
  $('#timeResult').css("visibility", "hidden");
};

/*Flight Level Scale*/

UWATimeline.prototype.loadFLSlider = function () {
  _that = this;
  var tooltip;
  var initialValue = this.activeSliderArr[this.value] || this.flightLevel;
  var completeArray = this.completeImgArray
  
  var sliderTooltip = function(event, ui) {
    var curValue = _that.activeSliderArr[ui.value] || initialValue;  
  
    tooltip = $('#amount').text(curValue);
    _that.prevValue = curValue;

    if (_that.initFlightLevel == true) {
      ui.value = 3;
      _that.initFlightLevel = false;
    }

    this.value = ui.value;
    _that.handleValue = ui.value;
    _that.prevIndex = ui.value || 3;
   
    $('.ui-slider-handle').html(tooltip);
    
    _that.changedHandle(event, this.value);
  
  };

 if (this.changeFLUnitsStatus == false) {
    $( "#slider-vertical" ).slider({
        orientation: "vertical",
        value: this.value,
        range: "min",
        min: this.min,
        max: this.max,
        
        create: sliderTooltip,
        slide: sliderTooltip,
        
    });
  }
  else if (this.changeFLUnitsStatus == true) {
    this.changeFLUnitsStatus == false;
  }
 
  this.initSliderValues(); // initialize FL Slider default values.

}; //End: loadFLSlider()

  UWATimeline.prototype.changedHandle = function (event, ui_value) {
    // Invoking weather layers (turbulence, icing, wind) 
    _that = this;
    this.value = ui_value;
     var s = sessionStorage.getItem('selectedLayers');
    s = JSON.parse(s);
    if (s) {
       _that.selectedLayers = s;
      var sLen = _that.selectedLayers.length,
      sLayers = _that.selectedLayers;
    }
    if (sliderFLMap[this.value] == 'sfc') {
      console.log("sfc working")
      _that.flightLevelVal = 'sfc';
    } 
    else {
      _that.flightLevelVal = "FL"+sliderFLMap[this.value];
    }
   
    var index;

    if (_that.flightLevelVal) {
        
      var validTime;
      if (tsStore.length > 0) { //check the array for flightLevel layers
        var len, product;
        len = tsStore.length;
        
       
        
        for (var i = 0; i < sLen; i++) {
           product = sLayers[i].product
 
          if ( product == "turbulence_tile"
            || product == "vorticity_tile"
            || product == "wind_tile"
            || product == "icing_tile") {
            
            for (var x = 0; x < len; x++) {
              product2 = tsStore[x].product;
              if (product == product2) {
                validTime = tsStore[x].VT;
                if (product == "wind_tile") {
                  index = 100;
                } else if (product == "turbulence_tile") {
                  index = 110;
                } else if (product == "icing_tile") {
                  index = 115;
                } else if (product == "vorticity_tile") {
                  index = 125;
                } else if (product == "rh_tile") {
                  index = 130;
                } else if (product == "temp_tile") {
                  index = 135;
                } else if (product == "height_tile") {
                  index = 140;
                } else if (product == "vector_tile") {
                  index = 145;
                }
                optObj = {grpName: "model", prodName: product, id: index};

                for (var y = 0; y < _that.completeImgArray.length; y++) {
                var id;
                
                  try {
                   
                    for (var z = 0; z < _that.completeImgArray[y].length; z++) {
                      
                      if (_that.completeImgArray[y][z].optObj.prodName == product) {
                        id = y;
                   // console.log("splice "+product)
                      _that.completeImgArray.splice(id, 1);
                     
                      break;
                      }

                    }
               
                  } catch(err) {
                    
                  }
                 _that.initialOMTCreate = true;
                 _that.imageOverlays(validTime, optObj);
                }
                
              }

            }
          }

       /*   if (product == 'pireps') {
        console.log("PIREPS Selected")
        //if (product == "pireps") {
          this.oms.unspiderfy()

          sliderVal = sliderFLMap[this.value];
   
         if (sliderVal == 530) {
            this.topPIREPAlt  = parseInt(sliderFLMap[this.value] + "00");
            this.lowerPIREPAlt = parseInt(sliderFLMap[this.value - 1] + "00");
            this.loadPIREPMarkers();
            return;
          }

          if (sliderVal == 'sfc') {
            this.topPIREPAlt  = parseInt(sliderFLMap[this.value + 1] + "00");
            this.lowerPIREPAlt = 0;
            this.loadPIREPMarkers(); 
            return;
          }

          if (sliderVal == 50) {
            this.topPIREPAlt  = parseInt(sliderFLMap[this.value + 1] + "00");
            this.lowerPIREPAlt = 0;
            this.loadPIREPMarkers(); 
            return;
          }

          this.topPIREPAlt  = parseInt(sliderFLMap[this.value + 1] + "00");
          this.lowerPIREPAlt = parseInt(sliderFLMap[this.value - 1] + "00");
          this.loadPIREPMarkers();


          console.log(this.lowerPIREPAlt + " -- " + this.topPIREPAlt)
        } */


        }
      }
    }

  };

  UWATimeline.prototype.zoomChange = function () {
    _that = this;
    mainMap.addListener('zoom_changed', function() {
      _that.initialOMTCreate = true;

    });
  };

  UWATimeline.prototype.initSliderValues = function () {
    _that = this;
   
    this.topVal.text(this.activeSliderArr[this.max]);
    this.bottomVal.text(this.activeSliderArr[this.min]);
    this.setPopupValues();

    //Flight level units (MB/FL)

    $('#fl_option').off().one('click', function () {
      _that.changeFLUnits("FL");
 
    });
    $('#mb_option').off().one('click', function () {

      _that.changeFLUnits("MB");
    });

  }; //End: intSliderValues

  UWATimeline.prototype.setPopupValues = function () {
    _that = this;
    var topVal = this.topVal.text();
    var bottomVal = this.bottomVal.text();
    var activeArr = this.activeSliderArr;
    var len = activeArr.length - 1;
    var tempTopArr = [];
    var newTopVal = $('#top_val').text();
    var newBottomVal = $('#bottom_val').text();
   
    var topTxt = activeArr[activeArr.length - 1];
    var bottomTxt = activeArr[0];
    this.handleIndex = $("#slider-vertical").slider("value");

    this.topVal.one('click', function() {
      _that.openPopup = "top";
     
    });

    this.bottomVal.one('click', function() {
      _that.openPopup = "bottom";

    });

    if (this.initFLState == true) {
      this.topValArray = activeArr;
      this.bottomValArray =activeArr;
      this.initFLState = false;
    }

    else {  // if top value not default
     
      if (this.openPopup == "top") {
        var index, index2;
      
        if (topVal == activeArr[activeArr.length - 1] && bottomVal == activeArr[0]) {
          $.each(activeArr, function( key, value ) {
            if (value == bottomVal) {
             index = key;
            }
            if (value == topVal) {
              index2 = key;
            }
          });

          this.topValArray = activeArr;
          this.bottomValArray = activeArr;

          this.changeFLSliderRange(index2, index);
        }

        else 
        {
          $.each(activeArr, function( key, value ) {
            if (value == bottomVal) {
             index = key;
            }
            if (value == topVal) {
              index2 = key;
            }
            
          });

          this.topValArray = activeArr.slice(index, activeArr.length);
          this.bottomValArray = activeArr.slice(0 , index2 + 1);
          
          this.changeFLSliderRange(index2, index);
        }
          
        if (this.selectedArrayVal == "FL") {   
          if (newTopVal < activeArr[this.prevIndex] ) {//&& newTopVal == activeArr[this.max]) {
            
            $('#amount').text(activeArr[this.handleIndex]);
          
           console.log("AA");
            $('#slider-vertical').slider("option", "value", this.prevIndex);
          }
          
          else if (newTopVal > activeArr[this.prevIndex]) {
            console.log("CC")
            
            $('#amount').text(activeArr[this.handleIndex]);
            $('#slider-vertical').slider("option", "value", this.handleIndex);
          } 
          else if (newTopVal < activeArr[handleKey]) {
            $('#amount').text(newTopVal);

          }

          else if (newTopVal == bottomVal) {
            var handleKey;
            $.each(activeArr, function( key, value ) {
              if (value == newTopVal && value == bottomVal) {
                handleKey = key;
              }
            });
            $('#amount').text(activeArr[handleKey]);
             console.log("L")
          }
        } //End: selectedArray = FL

        else if (this.selectedArrayVal == "MB") {
          if (newTopVal < activeArr[this.handleIndex]) {
            $('#amount').text(activeArr[this.handleIndex]);
            console.log("JJ")
          }
          else if (newTopVal > activeArr[this.handleIndex]) {
            $('#amount').text(newTopVal);
            console.log("FF")
          }
          
        } // selectedArray = MB

      } //End: if (this.openPopup == "top")

      else if (this.openPopup == "bottom") {
        var index;
       
        if (bottomVal == activeArr[0] && topVal == activeArr[activeArr.length - 1]) {
          $.each(activeArr, function( key, value ) {
            if (value == bottomVal) {
             index = key;
            }
            if (value == topVal) {
              index2 = key;
            }
          });
         
          this.topValArray = activeArr.slice(0, activeArr.length);
          this.bottomValArray = activeArr.slice(0, activeArr.length);
         
          this.changeFLSliderRange(index2, index);
        }
        
        else {
          $.each(activeArr, function( key, value ) {
            if (value == bottomVal) {
              index = key;
            }
            if (value == topVal) {
              index2 = key;
            }
          });
       
          this.topValArray = activeArr.slice(index, activeArr.length);
          console.log(this.topValArray)
          this.bottomValArray = activeArr.slice(0 ,index2 + 1);
         
          this.changeFLSliderRange(index2, index);

          if (this.selectedArrayVal == "FL") {
            if (newBottomVal > activeArr[this.handleIndex]) {
              console.log("MM")
              $('#amount').text(newBottomVal);
              $('#slider-vertical').slider("option", "value", this.handleIndex);
            }
            
            else if (newBottomVal < activeArr[this.handleIndex]) {
              console.log("NN")
              $('#amount').text(activeArr[this.handleIndex]);
              $('#slider-vertical').slider("option", "value", this.handleIndex);
            } 
            
            else if (newBottomVal == activeArr[this.handleIndex]) {
              console.log("OO")
              $('#amount').text(newBottomVal);
            } 
          } // End: selectedArray = "FL"
          
          else if (this.selectedArrayVal == "MB") {
            if (newBottomVal < activeArr[this.handleIndex]) {
              console.log("PP")
              $('#amount').text(newBottomVal);
            }

          } // End: selectedArray = "MB"
        }
      }
      else {
        this.topValArray = activeArr;
        this.bottomValArray = activeArr;
      }
    }
  
    this.populatePopups();
  };
  
  UWATimeline.prototype.populatePopups = function () {
    _that = this;
    var htmlTOutput = "";
    var htmlBOutput = "";
    var html,val;
   
    //Populate top popup
    for (i = this.topValArray.length - 1; i >= 0; i--) {
      val = this.topValArray[i];
      html = "<span class='popup_results'>" + val + "</span><br \>";
      htmlTOutput += html;
    }

    //Populate bottom popup
    for (i = this.bottomValArray.length - 1 ; i >= 0 ; i--) {
      val = this.bottomValArray[i];
      html = "<span class='popup_results'>" + val + "</span><br \>";
      htmlBOutput += html;
    }

    var topPopup = this.topVal.data('bs.popover');     
    topPopup.options.content = htmlTOutput;

    var bottomPopup = this.bottomVal.data('bs.popover');
    bottomPopup.options.content = htmlBOutput;

    $(document).one("click", '.popup_results', function() {  // when popup value is clicked
      var val = $(this).text();
      $('[data-toggle="popover"]').popover('hide');
      _that.changeFLSliderValue(val);
    });
    
  }; //End: setPopupValues()  
  
  UWATimeline.prototype.changeFLSliderValue = function (value) {
    if (this.openPopup == "top") {
      this.topVal.text(value);
    }
    else if (this.openPopup == "bottom") {
      this.bottomVal.text(value);
    }
   
    this.setPopupValues();
  }; //End: changeFLSliderValue()

  UWATimeline.prototype.changeFLSliderRange = function(maxIndex, minIndex) {
    
    minIndex = parseInt(minIndex);
    maxIndex = parseInt(maxIndex);
    this.handleIndex = $("#slider-vertical").slider("value");

    if (minIndex == 0) {
      $( "#slider-vertical" ).slider("option","min", this.activeSliderArr.length - this.activeSliderArr.length );
     
      v = this.activeSliderArr.length - maxIndex;
      $( "#slider-vertical" ).slider("option","max", this.activeSliderArr.length - v );
    }

    else {
      w = this.activeSliderArr.length - minIndex;
      $( "#slider-vertical" ).slider("option","min", this.activeSliderArr.length - w );
      
      x = this.activeSliderArr.length - maxIndex;
      $( "#slider-vertical" ).slider("option","max", this.activeSliderArr.length - x );

    }
    $( "#slider-vertical" ).slider("option","value", this.handleIndex);
 
  }; //End: changeFLSliderRange()

  UWATimeline.prototype.changeFLUnits = function (unit) {
    var index, index2;
    _that = this;
    this.changeFLUnitsStatus = true;
   
    if (unit == "FL") {
      this.activeSliderArr = sliderFLMap;
      this.selectedArrayVal = "FL";
      
      $('#mb_option').css('color','#9B9090');
      $('#fl_option').css('color','white');
      this.min = $('#slider-vertical').slider("option", "min");
      this.max = $('#slider-vertical').slider("option", "max");
    
      this.value = $('#slider-vertical').slider("option", "value");
      $('#amount').text(this.activeSliderArr[this.value]);
      this.loadFLSlider();
    }

    else if (unit == "MB") {
      this.activeSliderArr = sliderMBMap;
      this.selectedArrayVal = "MB";

      this.min = $('#slider-vertical').slider("option", "min");
      this.max = $('#slider-vertical').slider("option", "max");
      this.value =  $('#slider-vertical').slider("option", "value");
      
      $('#mb_option').css('color','white');
      $('#fl_option').css('color','#9B9090');
      $('#amount').text(this.activeSliderArr[this.value]);
      
      this.loadFLSlider();
     // this.populatePopups()
    }

  }; //End changeFLUnits()

      
UWATimeline.prototype.getMinFLValue = function () {
  this.min = $('#slider-vertical').slider("option", "min");
  return this.min;
};

UWATimeline.prototype.getMaxFLValue = function () {
  this.max = $('#slider-vertical').slider("option", "max");
  return this.max;
};


/* Animation Speed Logic */

UWATimeline.prototype.animSpeedInit = function () {
  $('#animSpeed').val("2x");
  this.animationSpeed = 2;
};

UWATimeline.prototype.animSpeedCalculator = function (sliderPosition, sliderTSVal) {
  this.animationSpeed
  var rightLimit = this.getTo(),
      leftLimit = this.getFrom();

  var bracketMaxPos_pixels = this.timeToPixels(rightLimit),
      bracketMinPos_pixels = this.timeToPixels(leftLimit),
      fpPbs = 30,
      pbsec_per_sec = 0.000115741,
      speedFactor = this.animationSpeed;
  
      timeDuration = (rightLimit - leftLimit);
      pixDiff = (bracketMaxPos_pixels - bracketMinPos_pixels)
  animationStepSize_pixels = ((speedFactor * pixDiff) / (parseFloat(fpPbs) * parseFloat(timeDuration) * parseFloat(pbsec_per_sec)))
  animationDuration = (((bracketMaxPos_pixels - sliderPosition) / animationStepSize_pixels) / fpPbs) * 1000;
 

  /*console.log("bracketMaxPos_pixels: " + bracketMaxPos_pixels);
   console.log("bracketMinPos_pixels: " + bracketMinPos_pixels);
   console.log("rightLimit: " + rightLimit);
   console.log("leftLimit: " + leftLimit);
    console.log("timeDuration: " + timeDuration);

   console.log("animationStepSize_pixels: " + animationStepSize_pixels);
  console.log("sliderPosition: " + sliderPosition)
  console.log("animationDuration: " + animationDuration) */


this.animationDuration = animationDuration
return animationDuration;/**/
  /* var leftPixel = this.timeToPixels(leftLimit),
      rightPixel = this.timeToPixels(rightLimit),
      maxWidthPixels = rightPixel - leftPixel;

  var pixelStep  = ((1 * this.animationSpeed) / maxWidthPixels);

  var animDuration = ((this.animationSpeed -(sliderPosition - leftPixel) * pixelStep)) * 1000
  this.animationDuration = animDuration
  
  console.log("animDuration: " + animDuration);
  return animDuration;*/


 

};

UWATimeline.prototype.animSpeedChange = function (speedVal) {

  console.log("anim speed: " + speedVal)
  switch (speedVal) {
    case '1x':
      this.animationSpeed = 1;
    break;
    case '2x':
      this.animationSpeed = 2;
    break;
    case '3x':
      this.animationSpeed = 3;
    break;
    case '4x':
      this.animationSpeed = 4;
    break;
    case '5x':
      this.animationSpeed = 5;
    break;

  }

  if (this.animState == true) {
    this.stopAnimation();
   this.animationDuration = this.animSpeedCalculator();
   this.playAnimation()

  }

};

// Timezone select option change event
$('#timeZoneSelect').on('change', function (e) {
    var optionSelected = $("option:selected", this);
    var valueSelected = this.value;
    uvMapSlider.setTimeZone(valueSelected);
});

var buttonId = $("div.iconStyle img");

buttonId.click(function(event) {
  if (event.target.id == "now") {
    uvMapSlider.nowButton("nowBtn");
  }
  else if (event.target.id == "brackets") {
    uvMapSlider.bracketsExtent();
  }
  else if (event.target.id == "zoomIn") {
    uvMapSlider.zoomIn();
  }
  else if (event.target.id == "zoomOut") {
    uvMapSlider.zoomOut();
  }
  else if (event.target.id == "da") {
    uvMapSlider.depArrExtent();
  }
  else if (event.target.id == "stop") {
    uvMapSlider.stopAnimation();
  }
  else if (event.target.id == "play") {
    uvMapSlider.playAnimation();
  }
});

$('#animSpeed').on('change', function (e) {
  var optionSelected = $("option:selected", this);
  var valueSelected = this.value;
  uvMapSlider.animSpeedChange(valueSelected);
});

