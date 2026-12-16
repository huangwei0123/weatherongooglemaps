#!/bin/bash
############

### @todo: Move Echo Tops bits into production context:
###		1)  adjust paths in Python and NCL scripts for use with /opt/ngwx/...
###		2)  check dependencies (e.g., toolsUI-4.6.jar)
###		3)  provide correct params to NCL script for zoomLevel, outFile, et al
###		4)  un-comment the Python and NCL commands below

echo "Downloading Echo Top data ..."
/opt/ngwx/bin/get_radar_echoTop_data.py

echo "Plotting Echo Top images ..."
/opt/ngwx/bin/multiTiler -P echo_top --limit-jobs 12 --publish-maps --delay-minutes 0 --interval-minutes 30

echo "Echo Tops completed."
exit
