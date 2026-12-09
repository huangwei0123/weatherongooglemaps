#!/bin/bash
service gwan stop
sudo -u www-data cp bin/cleanTiles.sh /opt/ngwx/bin/cleanTiles.sh
sudo -u www-data cp bin/getGFS /opt/ngwx/bin/getGFS
sudo -u www-data cp bin/getGrib.sh /opt/ngwx/bin/getGrib.sh
sudo -u www-data cp bin/multiTiler /opt/ngwx/bin/multiTiler
sudo -u www-data cp bin/scripts/high_level_sigwx.ncl /opt/ngwx/bin/scripts/high_level_sigwx.ncl
sudo -u www-data cp bin/scripts/low_level_sigwx.ncl /opt/ngwx/bin/scripts/low_level_sigwx.ncl
sudo -u www-data cp bin/scripts/prime_sigwx.ncl /opt/ngwx/bin/scripts/prime_sigwx.ncl
sudo -u www-data cp bin/scripts/surface_sigwx.ncl /opt/ngwx/bin/scripts/surface_sigwx.ncl
sudo -u www-data cp bin/updateKeys.sh /opt/ngwx/bin/updateKeys.sh
sudo -u www-data cp installation/slash/opt/gwan/0.0.0.0\:80/#0.0.0.0/csp/ngwx2TileOnDemand.cpp /opt/gwan/gwan-active/0.0.0.0\:80/#0.0.0.0/csp/ngwx2TileOnDemand.cpp
sudo -u www-data cp installation/slash/opt/gwan/0.0.0.0\:80/#0.0.0.0/csp/ngwx2UWWGFX.cpp /opt/gwan/gwan-active/0.0.0.0\:80/#0.0.0.0/csp/ngwx2UWWGFX.cpp
sudo -u www-data cp installation/slash/opt/gwan/0.0.0.0\:80/#0.0.0.0/handlers/main.cpp /opt/gwan/gwan-active/0.0.0.0\:80/#0.0.0.0/handlers/main.cpp
sudo -u www-data cp installation/slash/opt/gwan/include/ngwxHelpers.h /opt/gwan/gwan-active/include/ngwxHelpers.h
sudo -u www-data cp modules/contour.ncl /opt/ngwx/modules/contour.ncl
sudo -u www-data cp modules/filled_area.ncl /opt/ngwx/modules/filled_area.ncl
sudo -u www-data cp modules/front.ncl /opt/ngwx/modules/front.ncl
sudo -u www-data cp modules/high_low_symbols.ncl /opt/ngwx/modules/high_low_symbols.ncl
sudo -u www-data cp modules/icing.ncl /opt/ngwx/modules/icing.ncl
sudo -u www-data cp modules/jet.ncl /opt/ngwx/modules/jet.ncl
sudo -u www-data cp modules/resource.ncl /opt/ngwx/modules/resource.ncl
sudo -u www-data cp modules/thunder.ncl /opt/ngwx/modules/thunder.ncl
sudo -u www-data cp modules/turbulence.ncl /opt/ngwx/modules/turbulence.ncl
sudo -u www-data cp modules/utils.ncl /opt/ngwx/modules/utils.ncl
sudo -u www-data cp ngwx-release /opt/ngwx/ngwx-release
service gwan start
