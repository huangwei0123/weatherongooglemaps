undef("plot_a_domain")
procedure plot_a_domain(var:float, zoomLevel:integer, \
                        res:logical, outDir:string, \
                        productName:string, debug:logical)
local pixel
begin
   print("Plot a domain for zoomLevel: " + zoomLevel \
       + ", outDir: " + outDir)

   if(zoomLevel .gt. 6) then
      print("This NCL is designed to plot whole domain up to zoomLevel 6.")
      print("But you have set zoomLevel: " + zoomLevel)
      print("Quit without generate any images.")
      return
   end if

   factor = toint(2^zoomLevel)

   pixel = 256*factor
   if(zoomLevel .eq. 0) then
      outFile = outDir + "/" + productName + "_x_0_y_0_z_0.png"
   else
      outFile = outDir + "/" + productName + "_" + pixel + "x" + pixel + ".png"
   end if

   if(fileexists(outFile)) then
      print("Required image: <" + outFile + "> already exist.")
      print("Quit without doing anything.")
      return
   end if

   if(debug) then
      wks = get_wks(pixel, pixel, "x11", "debug")
   else
      wks = get_wks(pixel, pixel, "png", outFile)
   end if

   plot = gsn_csm_contour_map(wks, var, res)
   delete(wks)

   if((zoomLevel .gt. 0) .and. (.not. debug)) then
      cmd = "$NGWX_HOME/tod/slice_domain.sh " + outDir + " " + outFile + " " \
          + zoomLevel + " " + productName + " &"
      system(cmd)
   end if
end

