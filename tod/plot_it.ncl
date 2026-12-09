undef("plot_it")
procedure plot_it(zoomLevel:integer, var:float, \
                  productName:string, res:logical, \
                  lon:float, lat:float, \
                  uu:float, vv:float, tt:float, \
                  xStart:integer, yStart:integer, \
                  wePoint:float, nsPoint:float, \
                  outDir:string, debug:logical)
begin
   if("surface_contours_tile" .eq. productName) then
      if(zoomLevel .ge. 6) then
         plot_a_tile(var, res, zoomLevel, 6, \
                     xStart, yStart, \
                     wePoint, nsPoint, outDir, True, debug)
      else
         set_cn_line_res4zoom(res, zoomLevel)
         plot_a_domain(var, zoomLevel, res, outDir, debug)
      end if
   else
      if("wind_tile" .eq. productName) then
         if(zoomLevel .ge. 6) then
            plot_wind_temp_on_tile(zoomLevel, lon, lat, \
                                   uu, vv, tt, xStart, yStart, \
                                   wePoint, nsPoint, outDir, debug)
         else
            plot_wind_temp_on_domain(zoomLevel, lon, lat, \
                                     uu, vv, tt, outDir, debug)
         end if
      else
         if(zoomLevel .ge. 6) then
            plot_a_tile(var, res, zoomLevel, 6, \
                        xStart, yStart, \
                        wePoint, nsPoint, outDir, False, debug)
         else
            plot_a_domain(var, zoomLevel, res, outDir, debug)
         end if
      end if
   end if  
end

