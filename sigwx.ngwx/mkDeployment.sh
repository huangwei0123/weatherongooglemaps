#!/bin/bash
##########################################################
# Example:  ./mkDeployment.sh v1.0.1.42 CHG-118091
# ...but ALWAYS hand-edit the result, just in case.
##########################################################

baseline=$1
rev=$2

touch ./deployUpdate-${rev}.sh
chmod +x ./deployUpdate-${rev}.sh
echo "#!/bin/bash" > ./deployUpdate-${rev}.sh
echo "chown -R www-data:www-data ." >> ./deployUpdate-${rev}.sh
echo "service gwan stop" >> ./deployUpdate-${rev}.sh

git diff --name-status ${baseline}..${rev} | egrep -v "^[^[:blank:]][[:blank:]]+((\.git|RPMbin|mkDeployment|gwan-reference).*|.*\.so|pkgsrc.*\.rpm)" \
	| sed -re 's!(^[AM][[:blank:]]+)(.+)!sudo -u www-data mkdir -p `dirname /opt/ngwx/\2` ; cp -v \2 /opt/ngwx/\2!g' \
	-e 's!/opt/ngwx/installation/slash/opt/gwan!/opt/gwan/gwan-active!g' \
	-e 's!/opt/ngwx/installation/slash!!g' \
	-e 's!/opt/ngwx/pkgsrc/ngwx/targets!!g' \
	-e 's!(^D[[:blank:]]+)(.+)!rm -f /opt/ngwx/\2!g' \
	-e 's!:!\\:!g' >> ./deployUpdate-${rev}.sh

echo "service gwan start" >> ./deployUpdate-${rev}.sh
echo "" >> ./deployUpdate-${rev}.sh

exit
