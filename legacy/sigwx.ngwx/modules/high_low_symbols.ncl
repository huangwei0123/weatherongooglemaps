function high_low_options(zoom_level:integer)
begin
   opt = True

   opt@sht = 0.012      ; sign's size.

  ;opt@txFont            = 0
   opt@txFont            = 22          ; helvtica Bold
  ;opt@txFontColor_high  = 3           ; high color (Blue)
   opt@txFontColor_high  = "Blue"      ; high color (Blue)
  ;opt@txFontColor_low   = 2           ; low color (Red)
   opt@txFontColor_low   = "Red"       ; low color (Red)

   txFontHeightF        = 0.030
   txFontThicknessF     = 6.000

   factor = 0.65^zoom_level

   opt@txFontHeightF    = factor * txFontHeightF       ; font size
   opt@txFontThicknessF = factor * txFontThicknessF

   return opt
end

;--------------------------------------------------------------
;Precedure to plot high/low symbols

undef("plot_high_low_symbols")
procedure plot_high_low_symbols(num_symbols:integer, symbol_strs:string, wks, plot, opt)
local begTime, endTime, n, hl_info, \
      num_highs, high_lat, high_lon, high_tim, \
      num_lows, low_lat, low_lon, low_tim
begin
   begTime = get_cpu_time()
   print("num_symbols = " + num_symbols)

   num_highs = 0
   high_lat = new((/num_symbols/), float)
   high_lon = new((/num_symbols/), float)
   high_tim = new((/num_symbols/), long)

   num_lows = 0
   low_lat = new((/num_symbols/), float)
   low_lon = new((/num_symbols/), float)
   low_tim = new((/num_symbols/), long)

   do n = 0, num_symbols - 1
     ;print("symbol_strs: " + n + " <" + symbol_strs(n) + ">")
      hl_info := str_split(symbol_strs(n), " {}")

     ;print("hl_info = <" + hl_info + ">")

      if(hl_info(4) .eq. "H") then
         high_lon(num_highs) = tofloat(hl_info(1))
         high_lat(num_highs) = tofloat(hl_info(2))
         high_tim(num_highs) = tolong(hl_info(3))
         num_highs = num_highs + 1
         continue
      end if

      if(hl_info(4) .eq. "L") then
         low_lon(num_lows) = tofloat(hl_info(1))
         low_lat(num_lows) = tofloat(hl_info(2))
         low_tim(num_lows) = tolong(hl_info(3))
         num_lows = num_lows + 1
      end if
   end do

  ;print("num_highs = " + num_highs)
  ;print("num_lows = " + num_lows)

   txres                  = True
   txres@txFont           = opt@txFont
   txres@txFontHeightF    = opt@txFontHeightF
   txres@txFontThicknessF = opt@txFontThicknessF

   if(num_highs .gt. 1) then
      xh = new(num_highs, float)
      yh = new(num_highs, float)
      datatondc(plot, high_lon(0:num_highs-1), high_lat(0:num_highs-1), xh, yh)

      txres@txFontColor = opt@txFontColor_high
      gsn_text_ndc(wks, "H", xh, yh, txres)

      delete([/xh, yh/])
   end if

   if(num_lows .gt. 1) then
      xl = new((/num_lows/), float)
      yl = new((/num_lows/), float)
      datatondc(plot, low_lon(0:num_lows-1), low_lat(0:num_lows-1), xl, yl)

      txres@txFontColor = opt@txFontColor_low
      gsn_text_ndc(wks, "L", xl, yl, txres)

      delete([/xl, yl/])
   end if

   endTime = get_cpu_time()
   print("Time used for plotting high/low symbols: " + (endTime - begTime))

   delete([/begTime, endTime, n, hl_info, \
            num_highs, high_lat, high_lon, high_tim, \
            num_lows, low_lat, low_lon, low_tim/])
end

