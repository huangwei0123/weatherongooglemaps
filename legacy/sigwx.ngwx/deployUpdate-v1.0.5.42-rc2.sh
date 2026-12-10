#!/bin/bash
chown -R www-data:www-data .
service gwan stop
sudo -u www-data mkdir -p `dirname /opt/ngwx/bin/checkWxDrawPubs.sh` ; cp -v bin/checkWxDrawPubs.sh /opt/ngwx/bin/checkWxDrawPubs.sh
sudo -u www-data mkdir -p `dirname /opt/ngwx/bin/cleanTiles.sh` ; cp -v bin/cleanTiles.sh /opt/ngwx/bin/cleanTiles.sh
sudo -u www-data mkdir -p `dirname /opt/ngwx/bin/multiTiler` ; cp -v bin/multiTiler /opt/ngwx/bin/multiTiler
sudo -u www-data mkdir -p `dirname /opt/ngwx/bin/scripts/sigwx.ncl` ; cp -v bin/scripts/sigwx.ncl /opt/ngwx/bin/scripts/sigwx.ncl
sudo -u www-data mkdir -p `dirname /opt/ngwx/bin/updateKeys.sh` ; cp -v bin/updateKeys.sh /opt/ngwx/bin/updateKeys.sh
sudo -u www-data mkdir -p `dirname /opt/gwan/gwan-active/0.0.0.0\:80/#0.0.0.0/handlers/main.cpp` ; cp -v installation/slash/opt/gwan/0.0.0.0\:80/#0.0.0.0/handlers/main.cpp /opt/gwan/gwan-active/0.0.0.0\:80/#0.0.0.0/handlers/main.cpp
sudo -u www-data mkdir -p `dirname /opt/ngwx/published-tiles/blank_tile.png` ; cp -v installation/slash/opt/ngwx/published-tiles/blank_tile.png /opt/ngwx/published-tiles/blank_tile.png
sudo -u www-data mkdir -p `dirname /opt/ngwx/modules/contour.ncl` ; cp -v modules/contour.ncl /opt/ngwx/modules/contour.ncl
sudo -u www-data mkdir -p `dirname /opt/ngwx/modules/filled_area.ncl` ; cp -v modules/filled_area.ncl /opt/ngwx/modules/filled_area.ncl
sudo -u www-data mkdir -p `dirname /opt/ngwx/modules/front.ncl` ; cp -v modules/front.ncl /opt/ngwx/modules/front.ncl
sudo -u www-data mkdir -p `dirname /opt/ngwx/modules/high_low_symbols.ncl` ; cp -v modules/high_low_symbols.ncl /opt/ngwx/modules/high_low_symbols.ncl
sudo -u www-data mkdir -p `dirname /opt/ngwx/modules/icing.ncl` ; cp -v modules/icing.ncl /opt/ngwx/modules/icing.ncl
sudo -u www-data mkdir -p `dirname /opt/ngwx/modules/jet.ncl` ; cp -v modules/jet.ncl /opt/ngwx/modules/jet.ncl
sudo -u www-data mkdir -p `dirname /opt/ngwx/modules/thunder.ncl` ; cp -v modules/thunder.ncl /opt/ngwx/modules/thunder.ncl
sudo -u www-data mkdir -p `dirname /opt/ngwx/modules/turbulence.ncl` ; cp -v modules/turbulence.ncl /opt/ngwx/modules/turbulence.ncl
sudo -u www-data mkdir -p `dirname /opt/ngwx/modules/utils.ncl` ; cp -v modules/utils.ncl /opt/ngwx/modules/utils.ncl
sudo -u www-data mkdir -p `dirname /etc/cron.d/ngwxCron` ; cp -v pkgsrc/ngwx/targets/etc/cron.d/ngwxCron /etc/cron.d/ngwxCron
sudo -u www-data mkdir -p `dirname /opt/ngwx/published-tiles/convec_precip_tile/eKeys-forecastHour.json` ; cp -v pkgsrc/ngwx/targets/opt/ngwx/published-tiles/convec_precip_tile/eKeys-forecastHour.json /opt/ngwx/published-tiles/convec_precip_tile/eKeys-forecastHour.json
sudo -u www-data mkdir -p `dirname /opt/ngwx/published-tiles/convec_precip_tile/eKeys-zoomLevel.json` ; cp -v pkgsrc/ngwx/targets/opt/ngwx/published-tiles/convec_precip_tile/eKeys-zoomLevel.json /opt/ngwx/published-tiles/convec_precip_tile/eKeys-zoomLevel.json
sudo -u www-data mkdir -p `dirname /opt/ngwx/published-tiles/echo_top_tile/eKeys-forecastHour.json` ; cp -v pkgsrc/ngwx/targets/opt/ngwx/published-tiles/echo_top_tile/eKeys-forecastHour.json /opt/ngwx/published-tiles/echo_top_tile/eKeys-forecastHour.json
sudo -u www-data mkdir -p `dirname /opt/ngwx/published-tiles/echo_top_tile/eKeys-zoomLevel.json` ; cp -v pkgsrc/ngwx/targets/opt/ngwx/published-tiles/echo_top_tile/eKeys-zoomLevel.json /opt/ngwx/published-tiles/echo_top_tile/eKeys-zoomLevel.json
sudo -u www-data mkdir -p `dirname /opt/ngwx/published-tiles/fog_tile/eKeys-forecastHour.json` ; cp -v pkgsrc/ngwx/targets/opt/ngwx/published-tiles/fog_tile/eKeys-forecastHour.json /opt/ngwx/published-tiles/fog_tile/eKeys-forecastHour.json
sudo -u www-data mkdir -p `dirname /opt/ngwx/published-tiles/fog_tile/eKeys-zoomLevel.json` ; cp -v pkgsrc/ngwx/targets/opt/ngwx/published-tiles/fog_tile/eKeys-zoomLevel.json /opt/ngwx/published-tiles/fog_tile/eKeys-zoomLevel.json
sudo -u www-data mkdir -p `dirname /opt/ngwx/published-tiles/highlevel_symbols_tile/eKeys-zoomLevel.json` ; cp -v pkgsrc/ngwx/targets/opt/ngwx/published-tiles/highlevel_symbols_tile/eKeys-zoomLevel.json /opt/ngwx/published-tiles/highlevel_symbols_tile/eKeys-zoomLevel.json
sudo -u www-data mkdir -p `dirname /opt/ngwx/published-tiles/icing_tile/eKeys-flightLevel.json` ; cp -v pkgsrc/ngwx/targets/opt/ngwx/published-tiles/icing_tile/eKeys-flightLevel.json /opt/ngwx/published-tiles/icing_tile/eKeys-flightLevel.json
sudo -u www-data mkdir -p `dirname /opt/ngwx/published-tiles/icing_tile/eKeys-forecastHour.json` ; cp -v pkgsrc/ngwx/targets/opt/ngwx/published-tiles/icing_tile/eKeys-forecastHour.json /opt/ngwx/published-tiles/icing_tile/eKeys-forecastHour.json
sudo -u www-data mkdir -p `dirname /opt/ngwx/published-tiles/icing_tile/eKeys-zoomLevel.json` ; cp -v pkgsrc/ngwx/targets/opt/ngwx/published-tiles/icing_tile/eKeys-zoomLevel.json /opt/ngwx/published-tiles/icing_tile/eKeys-zoomLevel.json
sudo -u www-data mkdir -p `dirname /opt/ngwx/published-tiles/ir_sat_tile/eKeys-zoomLevel.json` ; cp -v pkgsrc/ngwx/targets/opt/ngwx/published-tiles/ir_sat_tile/eKeys-zoomLevel.json /opt/ngwx/published-tiles/ir_sat_tile/eKeys-zoomLevel.json
sudo -u www-data mkdir -p `dirname /opt/ngwx/published-tiles/lowlevel_symbols_tile/eKeys-zoomLevel.json` ; cp -v pkgsrc/ngwx/targets/opt/ngwx/published-tiles/lowlevel_symbols_tile/eKeys-zoomLevel.json /opt/ngwx/published-tiles/lowlevel_symbols_tile/eKeys-zoomLevel.json
sudo -u www-data mkdir -p `dirname /opt/ngwx/published-tiles/precip_tile/eKeys-forecastHour.json` ; cp -v pkgsrc/ngwx/targets/opt/ngwx/published-tiles/precip_tile/eKeys-forecastHour.json /opt/ngwx/published-tiles/precip_tile/eKeys-forecastHour.json
sudo -u www-data mkdir -p `dirname /opt/ngwx/published-tiles/precip_tile/eKeys-zoomLevel.json` ; cp -v pkgsrc/ngwx/targets/opt/ngwx/published-tiles/precip_tile/eKeys-zoomLevel.json /opt/ngwx/published-tiles/precip_tile/eKeys-zoomLevel.json
sudo -u www-data mkdir -p `dirname /opt/ngwx/published-tiles/preliminary_symbols_tile/eKeys-zoomLevel.json` ; cp -v pkgsrc/ngwx/targets/opt/ngwx/published-tiles/preliminary_symbols_tile/eKeys-zoomLevel.json /opt/ngwx/published-tiles/preliminary_symbols_tile/eKeys-zoomLevel.json
sudo -u www-data mkdir -p `dirname /opt/ngwx/published-tiles/surface_contours_tile/eKeys-forecastHour.json` ; cp -v pkgsrc/ngwx/targets/opt/ngwx/published-tiles/surface_contours_tile/eKeys-forecastHour.json /opt/ngwx/published-tiles/surface_contours_tile/eKeys-forecastHour.json
sudo -u www-data mkdir -p `dirname /opt/ngwx/published-tiles/surface_contours_tile/eKeys-zoomLevel.json` ; cp -v pkgsrc/ngwx/targets/opt/ngwx/published-tiles/surface_contours_tile/eKeys-zoomLevel.json /opt/ngwx/published-tiles/surface_contours_tile/eKeys-zoomLevel.json
sudo -u www-data mkdir -p `dirname /opt/ngwx/published-tiles/surface_symbols_tile/eKeys-zoomLevel.json` ; cp -v pkgsrc/ngwx/targets/opt/ngwx/published-tiles/surface_symbols_tile/eKeys-zoomLevel.json /opt/ngwx/published-tiles/surface_symbols_tile/eKeys-zoomLevel.json
sudo -u www-data mkdir -p `dirname /opt/ngwx/published-tiles/turbulence_tile/eKeys-flightLevel.json` ; cp -v pkgsrc/ngwx/targets/opt/ngwx/published-tiles/turbulence_tile/eKeys-flightLevel.json /opt/ngwx/published-tiles/turbulence_tile/eKeys-flightLevel.json
sudo -u www-data mkdir -p `dirname /opt/ngwx/published-tiles/turbulence_tile/eKeys-forecastHour.json` ; cp -v pkgsrc/ngwx/targets/opt/ngwx/published-tiles/turbulence_tile/eKeys-forecastHour.json /opt/ngwx/published-tiles/turbulence_tile/eKeys-forecastHour.json
sudo -u www-data mkdir -p `dirname /opt/ngwx/published-tiles/turbulence_tile/eKeys-zoomLevel.json` ; cp -v pkgsrc/ngwx/targets/opt/ngwx/published-tiles/turbulence_tile/eKeys-zoomLevel.json /opt/ngwx/published-tiles/turbulence_tile/eKeys-zoomLevel.json
sudo -u www-data mkdir -p `dirname /opt/ngwx/published-tiles/wind_tile/eKeys-flightLevel.json` ; cp -v pkgsrc/ngwx/targets/opt/ngwx/published-tiles/wind_tile/eKeys-flightLevel.json /opt/ngwx/published-tiles/wind_tile/eKeys-flightLevel.json
sudo -u www-data mkdir -p `dirname /opt/ngwx/published-tiles/wind_tile/eKeys-forecastHour.json` ; cp -v pkgsrc/ngwx/targets/opt/ngwx/published-tiles/wind_tile/eKeys-forecastHour.json /opt/ngwx/published-tiles/wind_tile/eKeys-forecastHour.json
sudo -u www-data mkdir -p `dirname /opt/ngwx/published-tiles/wind_tile/eKeys-zoomLevel.json` ; cp -v pkgsrc/ngwx/targets/opt/ngwx/published-tiles/wind_tile/eKeys-zoomLevel.json /opt/ngwx/published-tiles/wind_tile/eKeys-zoomLevel.json
service gwan start

