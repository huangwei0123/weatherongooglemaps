@import url(https://fonts.googleapis.com/css?family=Roboto+Condensed:400,300,700);
html, body { height: 100%; margin: 0; padding: 0; }
body { min-width: 550px; }

#map {
   height: 100%;
   position: relative;
   float: left;
}
#mydiv > .btn-default {
  background:transparent;
}

#time_slider {
   z-index: 2;
}
/** Timeline Styling **/
#timelineDiv {
  height: 100px;
  position: absolute;
  top: 81.5%;
  left:1%;
  border-radius: 4px;
  max-width : 950px;
  
}
#timeHeading{
  padding:10px 5px;
  font-weight: 400;
  font-size: 15px;

}
#timelineBar {
  padding-left: 25px;
  padding-top: 2px;
}
.timelineStyle
{
  background-color:rgba(0,0,0, .6);
  background-image: none;
  filter: alpha(opacity=60);
  
  font-family: "Roboto Condensed";
  color: white;
  font-weight: 300;
  padding-top: 10px;
  padding-bottom: 50px;
}

.irs {
  width: 100% !important;
}

@media screen and (max-width: 1000px) {
  #timelineBar {
    left: 1%;
  }
  #timelineDiv {
    width: 97%;
  }
  #iconDiv {
    width: auto;
  }

}
@media screen and (max-width: 985px) {
  #timelineBar {
    left: 3%;
  }
}

@media screen and (max-width: 779px) {
  #timelineBar {
    left: 0.5%;
  }

}
@media screen and (max-width: 550px) {
  #timelineDiv {
    visibility: hidden;
  }
  .irs-from, .irs-to {
    display: none;!important
  }
}

.innerTimeLine {
  opacity: 1.0;
  filter: alpha(opacity=100);
}

#timeLineRow {
  height: 55px;
  margin-top: 4px;
}


/** Timeline Icons **/
  .iconStyle {
    float:left;
    padding-right: 5px;
  }
  .iconStyle:hover {
    cursor: pointer;
    opacity: 0.5;
    filter: alpha(opacity=50);
  }
  #iconDiv {
    float:right;
    padding-right: 0;
    
  }

/** irs slider styling **/
  
  /*span.irs-from { visibility: hidden; }*/

  .irs-grid-pol.small {visibility: hidden;}


  /** Icons Styling and Positioning **/

  .timeNow {
     width: 11px; height: 18px;
    top: 35px;
    background-position: 0 -120px;
    position: absolute; 
    display: block;
    cursor: default;
    z-index: 1;
    margin-left:-3px;

  }
  .animStart {
    background-image: url(http://origin2.universalweather.net/api/weather/wxportal?imageName=BracketL);
    width: 11px; height: 35px;
    top: 15px;
    background-position:-1px -3px;
    background-repeat: no-repeat;
    position: absolute; 
    display: block;
    cursor: default;
    z-index: 1;
    margin-left:0px;
    
  }
  .animEnd {
    background-image: url(http://origin2.universalweather.net/api/weather/wxportal?imageName=BracketR3);
    width: 20px; height: 40px;
    top: 13.5px;
    background-position:-1px -3px;
    background-repeat: no-repeat;
    position: absolute; 
    display: block;
    cursor: default;
    z-index: 1;  
    margin-left:-1px;
   
  }
  
  .timeDep {
    z-index: 1  ;
    font-size: 16px;
  }
  .timeArrive {
     z-index: 2;
     font-size: 18px;
  }

/* Labels styling */
  .startDate {
    position: absolute; display: block;
    left: 0;
    cursor: default;
    margin-left: -4px;
  }
  .endDate {
    position: absolute; display: block;
    right: 0;
    cursor: default;
  }
.startDate, .endDate {
    color: #fff;
    font-size: 10px; line-height: 1.333;
    text-shadow: none;
    top: -4px; padding: 1px 3px;
    background: #20b426;
    -moz-border-radius: 4px;
    border-radius: 4px;
    opacity: 0.7;
    filter: alpha(opacity: 70);

}


/* UTC Dropdown menu styling */

div.dropdown-menu.open {
  padding-left: 5px;
  border: 1px solid #ffffff;
  background-color: black;
  opacity: 0.9;
  filter: alpha(opacity:90);
  color:#ffffff;

}
.dropdown-menu>li>a {
  font-family: 'Roboto Condensed',serif;
  padding-right:25px;
  font: 12px;
  background-color: black;
  color:white;
}  
.bootstrap-select>.dropdown-toggle {
  color:white;
  opacity: 1;
  font-family: 'Roboto Condensed',serif;
  font-size: 12px;
  background-color:transparent;
  padding-right:20px;
  text-align: center;
  margin-top:11px;


}
.open>.dropdown-toggle.btn-default {
  color:white;
  background-color: transparent;
  border-color: white;

}
.open>.dropdown-toggle.btn-default:hover {
  color:white;
  background-color: transparent;
  border-color: white;
  opacity:0.8;
}

.slider {
  background: url(http://origin2.universalweather.net/api/weather/wxportal?imageName=dot_animation3) no-repeat;
  position: relative;
  height: 30px;
  width: 30px;
  z-index: 4;
  display: block;
  background-position: -4px 10px;
  margin-left: -6px;

}
#timeResult {
  width:100px;
  height: 25px;
  background-color: #20b426;
  padding-top: 3px;
  color: white;
  border-radius: 4px;
  visibility: hidden;
}

#timeTooltip {
  position: relative;
  display: block;
  top: -100%;
  z-index: 2;
  width:60px;
  margin-left: -2%;
  height: 20px;
  background-color: #20b426;
  padding-top: 3px;
  text-align: center;
  color: white;
  border-radius: 4px;
  visibility: visible;
  font-family: 'Roboto Condensed';
  font-size: 11px;
}

#fl_outerDiv {
    top: 30%;
    left: 2%;
    position: absolute;
    height: 300px;
    background: rgba(0,0,0, .6);
    width: 120px;
    font-family: "Roboto Condensed";
    font-weight: 400;
    color: white;
  }

  #slider-vertical {
    height:240px;
    width: 4px;
  }

  #slider_div {
    position: absolute;
    left: 25px;
    /*background-color: grey; */
    padding-left: 30px;
    width: 50px;
    float: left;
    top: 30px;
  }

  #fl_mb_option {
    position:absolute;
    left: 50px;
    
    z-index: 1;
  }

  #top_val {
    position: absolute;
    top: 25px;
    left: 12px;
    z-index: 1;
    cursor: pointer;
    text-align: right;
    width:30px;
  }

  #bottom_val {
    position: absolute;
    top: 265px;
    left: 12px;
    z-index: 1;
    cursor: pointer;
    width: 30px;
    text-align: right;
    
  }

  #mb_option, #fl_option {
    cursor: pointer;
  }
  #mb_option {
    color : #9B9090;
  }
  #fl_label {
    position: absolute;
    top: 130px;
    left: 10px;
  }
  
  #amount {
    position:absolute;
    border:0; 
    color:#ffffff; 
    font-weight:400;
    background: #0073EA;
    padding-left: 5px;
    padding-right: 5px;
    width:40px;
    text-align: center;
    margin-left: 25px;
    top: -1px;
    font-family: 'Roboto Condensed'
  }

  /* Slider styling */
  /*Edited by:Lakmal
  Removing this styles as these two standard classes being used in many places*/
  /*.ui-widget-content, .ui-widget-header {
    width: 4px;
  }
  }*/
  
  .ui-widget-header {
    background: white;
  }
    
  .ui-widget-content .ui-slider-handle.ui-state-default {
    margin-left: -5px;
    border-radius: 20px;
    width: 20px;
    height: 20px;
    border: 2px solid white;
    background: #0073ea;
  } 

  .ui-widget-content .ui-slider-handle.ui-state-focus {
    outline: 0;
  }
  .ui-widget-content .ui-slider-handle.ui-state-focus, .ui-widget-content .ui-slider-handle.ui-state-hover {
    background: #00c7d7;
    border-color: #ffffff;
  }
  .ui-corner-all, .ui-corner-top, .ui-corner-bottom {
    border-top-left-radius: 0;
    border-bottom-left-radius: 0; 
    border-top-right-radius: 0; 
    border-bottom-right-radius: 0; 
  }
  .ui-draggable-handle {
    cursor: pointer !important;
  }


/* Styling the Popup Window */
  .popover {
    background: #0073EA;
    font-family: 'Roboto Condensed';
    font-size: 14px;
  }
  .popover.right {
    margin-left: 33px;
  }
  .popover.right .arrow:after {
    border-right-color: #0073EA;
  }
  .popover-content {
      padding: 9px 20px;
  }
  .popup_results {
    cursor: pointer;
  }
  .popup_results:hover {
    opacity: 0.7;
  }

  #sliderClick {
    
    height: 15px;
    top: -47%;
    position: relative;
    display: block;
    overflow: hidden;
    outline: none !important;
  }

  /* Departure and Arrival Styles */
  .addDep, .addArrival {
    top: 35px;
    position: absolute; 
    display: block;
    cursor: default;
    z-index: 1;
    
  }

  /* Animation Speed Dropdown Styles */
  /*#animSpeed {
    color: black;

  }*/

#animSpeedDiv {
  margin-top: -7px;
  margin-left: -5px;
  font-weight: 300;
}

button.btn.dropdown-toggle.btn-default {
  margin-top: 2px;
}

/* Model Layer Valid Time Labels  : by Wachira*/
#modelTimeDiv {
  top: 76.5%;
  /*left: 78%;*/
  position: absolute;
  height: 27px;
  background: rgba(255,255,255, .8);
  width: auto;
  font-family: "Roboto Condensed";
  font-weight: 700;
  color: black;
  padding: 5px 5px 5px 6px;
}

#scaleDiv {
  position: absolute;
  width:130px;
  height: 350px;
 /* background: rgba(255,255,255, .8);*/
  top: 22%;
  left: 82%;
}

#precipDiv {
  background-image: url("../img/icons/precip.png");
  background-repeat: no-repeat;
  background-position: 0 0px;
  position: absolute;
  /*top:-7%;*/
  width: 125px;
  height: 350px;
}

#turbDiv {
  background-image: url("../img/icons/turb.png");
  background-repeat: no-repeat;
  background-position: 0 0px;
  position: absolute;
 /* top: 60%;*/
  width: 125px;
  height: 133px;
}

#icingDiv {
  background-image: url("../img/icons/icing.png");
  background-repeat: no-repeat;
  background-position: -2px 0px;
  position: absolute;
 /* top: 65%; */
  width: 125px;
  height: 133px;
}

#fogDiv {
  background-image: url("../img/icons/fog.png");
  background-repeat: no-repeat;
  background-position: -2px 0px;
  position: absolute;
 /* top: 60%;*/
  width: 125px;
  height: 133px;
}

#vortDiv {
  background-image: url("../img/icons/vort.png");
  background-repeat: no-repeat;
  background-position: 0 0px;
  position: absolute;
 /* top: 60%;*/
  width: 125px;
  height: 133px;
}

#rhDiv {
  background-image: url("../img/icons/rh.png");
  background-repeat: no-repeat;
  background-position: 0 0px;
  position: absolute;
 /* top: 60%;*/
  width: 125px;
  height: 133px;
}

