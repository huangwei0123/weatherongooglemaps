undef("plot_it")
procedure plot_it(var:float, res:logical, opt:logical, \
                  lon:float, lat:float, \
                  uu:float, vv:float, tt:float, \
                  wePoint:float, nsPoint:float, \
                  debug:logical)
begin
   if("surface_contours_tile" .eq. opt@productName) then
      if(opt@zoomLevel .ge. 6) then
         plot_a_tile(var, res, opt@zoomLevel, 6, \
                     opt@ctx, opt@cty, wePoint, nsPoint, \
                     opt@outDir, opt@productName, True, debug)
      else
         res@gsnAddCyclic = False
         set_cn_line_res4zoom(res, opt@zoomLevel)
         plot_a_domain(var, zoomLevel, res, opt@outDir, \
                       opt@productName, debug)
      end if
   else
      if("wind_tile" .eq. opt@productName) then
         if(opt@zoomLevel .ge. 6) then
            plot_wind_temp_on_tile(opt@zoomLevel, lon, lat, \
                                   uu, vv, tt, opt@ctx, opt@cty, \
                                   wePoint, nsPoint, opt@outDir, debug)
         else
            plot_wind_temp_on_domain(opt@zoomLevel, lon, lat, \
                                     uu, vv, tt, opt@outDir, debug)
         end if
      else
         res@gsnAddCyclic = False
         if(opt@zoomLevel .ge. 6) then
            plot_a_tile(var, res, opt@zoomLevel, 6, \
                        opt@ctx, opt@cty, wePoint, nsPoint, \
                        opt@outDir, opt@productName, False, debug)
         else
            plot_a_domain(var, opt@zoomLevel, res, opt@outDir, \
                          opt@productName, debug)
         end if
      end if
   end if  
end

