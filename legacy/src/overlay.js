/*
 * This demo illustrates the coordinate system used to display map tiles in the
 * API.
 *
 * Tiles in Google Maps are numbered from the same origin as that for
 * pixels. For Google's implementation of the Mercator projection, the origin
 * tile is always at the northwest corner of the map, with x values increasing
 * from west to east and y values increasing from north to south.
 *
 * Try panning and zooming the map to see how the coordinates change.
 */

var my_img_dir = '/Users/weihuang/gm/images/';
var zoom_level = 2;
var tile_x = 0;
var tile_y = 0;

/** @constructor */
function CoordMapType(tileSize)
{
   this.tileSize = tileSize;
}

CoordMapType.prototype.getTile = function(coord, zoom, ownerDocument)
{

   var div = ownerDocument.createElement('div');

   div.innerHTML = coord;
   div.style.width = this.tileSize.width + 'px';
   div.style.height = this.tileSize.height + 'px';
   div.style.fontSize = '10';
   div.style.borderStyle = 'solid';
   div.style.borderWidth = '1px';
   div.style.borderColor = '#AAAAAA';
   return div;
};

function print_img_name(img_wanted)
{
 //var bound = Math.pow(2, zoom_level);
 //var img_wanted = my_img_dir + 'z_' + zoom_level + '/tile_' + tile_x + '_' +
 //    (bound - 1 - tile_y) + '.png';
   document.write("Need to generated image: <" + img_wanted + "><br>");
   document.write(img_wanted + "<br>");

   return true
}

var sigwxTypeOptions =
{
   getTileUrl: function(coord, zoom)
   {
      var normalizedCoord = getNormalizedCoord(coord, zoom);

      if(!normalizedCoord)
      {
        return null;
      }
      var bound = Math.pow(2, zoom);

      if(zoom < 7)
      {
         return my_img_dir + 'z_' + zoom + '/tile_' + normalizedCoord.x + '_' +
               (bound - normalizedCoord.y - 1) + '.png';
      }
      else
      {
         var img_wanted = my_img_dir + 'z_' + zoom + '/tile_' + normalizedCoord.x + '_' +
             (bound - normalizedCoord.y - 1) + '.png';
       //document.write("Need to generated image: <" + img_wanted + "><br>");
       //document.write(img_wanted + "<br>");
       //alert("Need to generated image: <" + img_wanted + "><br>");
         var prt = print_imag_name(img_wanted);
         return null;
      }
   },
   tileSize: new google.maps.Size(256, 256),
   maxZoom: 8,
   minZoom: 2,
   radius: 1738000,
   name: 'Sigwx'
};

var sigwxMapType = new google.maps.ImageMapType(sigwxTypeOptions);

// Normalizes the coords that tiles repeat across the x axis (horizontally)
// like the standard Google map tiles.
function getNormalizedCoord(coord, zoom)
{
   var y = coord.y;
   var x = coord.x;

 //tile range in one direction range is dependent on zoom level
 //0 = 1 tile, 1 = 2 tiles, 2 = 4 tiles, 3 = 8 tiles, etc
   var tileRange = 1 << zoom;

 //don't repeat across y-axis (vertically)
   if(y < 0 || y >= tileRange)
   {
      return null;
   }

 //repeat across x-axis
   if(x < 0 || x >= tileRange)
   {
      x = (x % tileRange + tileRange) % tileRange;
   }

   zoom_level = zoom;
   tile_x = x;
   tile_y = y;

   return { x: x,
            y: y
          };
}

var map;

function initialize()
{
   var myLatlng = new google.maps.LatLng(0, 0);
   var mapOptions =
   {
      zoom: 2,
      center: myLatlng,
   };

   map = new google.maps.Map(document.getElementById('map-canvas'),
                             mapOptions);

 //Insert this overlay map type as the first overlay map type at
 //position 0. Note that all overlay map types appear on top of
 //their parent base map.
   map.overlayMapTypes.insertAt(0, sigwxMapType);
   map.setMapTypeId(google.maps.MapTypeId.SATELLITE);
}

google.maps.event.addDomListener(window, 'load', initialize);

