#!/usr/bin/env bash

readonly SCRIPT_VERSION=1.0.0

readonly SCRIPT_NAME=$(basename ${BASH_SOURCE[0]})
readonly SCRIPT_DIR=$(dirname ${BASH_SOURCE[0]})
readonly SCRIPT_PATH=${BASH_SOURCE[0]}

function echo_usage()
{
	echo "${SCRIPT_NAME} - Version ${SCRIPT_VERSION}"
	echo ""
	echo "Provision a Vagrant virtual machine."
	echo ""
	echo "Usage: ${SCRIPT_NAME} [options]"
	echo ""
	echo "Options:"
	echo "      --help     Output this help information."
	echo "  -v, --version  Output the version."
}

# ANSI color escape sequences for use in echo_color().
readonly BLACK='\e[30m'
readonly RED='\e[31m'
readonly GREEN='\e[32m'
readonly YELLOW='\e[33m'
readonly BLUE='\e[34m'
readonly MAGENTA='\e[35m'
readonly CYAN='\e[36m'
readonly WHITE='\e[37m'
readonly RESET='\e[0m'

# Echo a color message.
# Echoing ANSI escape codes for color works, yet tput does not.
# This may be caused by tput not being able to determine the terminal type.
# Usage: echo_color color message
function echo_color()
{
	local color=${1}
	local message=${2}
	echo -e "${color}${message}${RESET}"
}

# Echo an informational message.
# Usage: echo_info message
function echo_info()
{
	local message=${1}
	echo_color ${CYAN} "${message}"
}

# Echo a warning message.
# Usage: echo_warning message
function echo_warning()
{
	local message=${1}
	echo_color ${YELLOW} "${message}"
}

# Echo an error message.
# Usage: echo_error message
function echo_error()
{
	local message=${1}
	echo_color ${RED} "${SCRIPT_NAME}: Error: ${message}"
}

# Echo an error message and exit.
# Usage: echo_error_and_exit message
function echo_error_and_exit()
{
	local message=${1}
	echo_error "${message}"
	exit 1
}

# Set the mode of a file or directory.
# Specify whether to use sudo when setting the mode.
# Valid values for use_sudo are "use_sudo", or any other value to indicate no sudo.
# Usage: set_mode use_sudo mode file_or_dir
function set_mode()
{
	local use_sudo=${1}
	local mode=${2}
	local file_or_dir=${3}
	echo_info "Setting mode for ${file_or_dir} to ${mode} ..."
	if [ "${use_sudo}" = "use_sudo" ]; then
		sudo chmod ${mode} ${file_or_dir}
	else
		chmod ${mode} ${file_or_dir}
	fi
}

# Set the user and group of a file or directory.
# Usage: set_user_group user group file_or_dir
function set_user_group()
{
	local user=${1}
	local group=${2}
	local file_or_dir=${3}
	echo_info "Setting user and group for ${file_or_dir} to ${user}:${group} ..."
	sudo chown ${user}:${group} ${file_or_dir}
}

# Set the mode, user, and group of a file or directory.
# Usage: set_mode_user_group mode user group file_or_dir
function set_mode_user_group()
{
	local mode=${1}
	local user=${2}
	local group=${3}
	local file_or_dir=${4}
	set_mode use_sudo ${mode} ${file_or_dir}
	set_user_group ${user} ${group} ${file_or_dir}
}

# Create a directory, if it does not exist.
# Specify whether to use sudo when setting the mode.
# Valid values for use_sudo are "use_sudo", or any other value to indicate no sudo.
# Usage: create_dir use_sudo dir
function create_dir()
{
	local use_sudo=${1}
	local dir=${2}
	[ -d ${dir} ] && return
	echo_info "Creating ${dir} ..."
	if [ "${use_sudo}" = "use_sudo" ]; then
		sudo mkdir -p ${dir}
	else
		mkdir -p ${dir}
	fi
}

# Create a directory, if it does not exist.
# If created, then set the mode, user, and group of the new directory.
# Usage: create_dir_with_mode_user_group mode user group dir
function create_dir_with_mode_user_group()
{
	local mode=${1}
	local user=${2}
	local group=${3}
	local dir=${4}
	[ -d ${dir} ] && return
	create_dir use_sudo ${dir}
	set_mode_user_group ${mode} ${user} ${group} ${dir}
}

# Check if a program exists and is executable by this user.
# Echo an error message and exit the script if the program does not exist or is not executable by this user.
# Usage: check_program program
function check_program()
{
	local program=${1}
	echo_info "Checking for program '${program}' ..."
	local full_path=$(type -P ${program})
	if [ -z "${full_path}" ]; then
		echo_error_and_exit "Cannot find '${program}'."
	fi
	echo_info "Found program '${program}' at '${full_path}'."
	if [ ! -x "${full_path}" ]; then
		echo_error_and_exit "'${full_path}' is not executable."
	fi
}

# Attempt a command up to four times; one initial attempt followed by three reties.
# Attempts are spaced 15 seconds apart.
# Echo an error message and exit the script if the command fails after all retries.
# Usage: retry_if_fail command args
function retry_if_fail()
{
	echo_info "Attempting command: '${*}'"
	${*}
	if [ ${?} -ne 0 ]; then
		local max_retries=3
		local retry=1
		local retry_wait=15
		while [ ${retry} -le ${max_retries} ]; do
			echo_warning "'${*}' failed. Will retry in ${retry_wait} seconds."
			sleep ${retry_wait}
			echo_info "Retrying '${*}' (${retry} of ${max_retries}) ..."
			${*} && break
			retry=$[$retry + 1]
		done
		if [ ${retry} -gt ${max_retries} ]; then
			echo_error_and_exit "'${*}' failed after $[$max_retries + 1] attempts."
		fi
	else
		echo_info "'${*}' succeeded."
	fi
}

# Add an entry to the installation manifest, if it is not already there.
# Usage: add_to_manifest entry
function add_to_manifest()
{
	local entry=${1}
	grep -Fxq "${entry}" ${INSTALLATION_MANIFEST_FILE} && return
	echo_info "Adding ${entry} to ${INSTALLATION_MANIFEST_FILE} ..."
	echo "${entry}" >> ${INSTALLATION_MANIFEST_FILE}
}

# Modes for provisioned directory and file assets.
# This will keep things private.
# Along with other things, these modes are also used for private keys and credentials.
readonly ASSET_NO_GROUP_OTHER_MODE=go-rwx
readonly ASSET_DIR_MODE=u+rwx,${ASSET_NO_GROUP_OTHER_MODE}
readonly ASSET_FILE_MODE=u+rw-x,${ASSET_NO_GROUP_OTHER_MODE}
readonly ASSET_SCRIPT_MODE=u+rwx,${ASSET_NO_GROUP_OTHER_MODE}

# Parse the options using GNU getopt.
# On Mac OS X and FreeBSD, you have to install GNU getopt separately.
readonly GETOPT_SHORT_OPTIONS="v"
readonly GETOPT_LONG_OPTIONS="help,version"
parsed_args=$(getopt -o ${GETOPT_SHORT_OPTIONS} -l ${GETOPT_LONG_OPTIONS} -n ${SCRIPT_NAME} -- "${@}")
return_code=${?}
readonly PARSED_ARGS=${parsed_args}
if [ ${return_code} -ne 0 ]; then
	echo_error_and_exit "getopt returned ${return_code}" >&2
fi

# Re-index positional arguments to match parsed structure.
# The quotes around "${PARSED_ARGS}" are necessary.
eval set -- "${PARSED_ARGS}"

# Parse the command line arguments.
while true; do
	case "${1}" in
		--help)
			echo_usage
			exit 0
			;;
		-v | --version)
			echo "${SCRIPT_VERSION}"
			exit 0
			;;
		--)
			shift
			break
			;;
	esac
done
if [ ${#} -gt 0 ]; then
	while [ ${#} -gt 0 ]; do
		echo_error "Invalid argument -- '${1}'" >&2
		shift
	done
	exit 1
fi

echo_info "Script: ${SCRIPT_PATH}"
echo_info "Current user: $(whoami)"
echo_info "Home directory: ${HOME}"
echo_info "Current directory: $(pwd)"

readonly DEV_SYS_HOME_DIR=$(eval echo ~${DEV_SYS_USER})
echo_info "DEV_SYS user: ${DEV_SYS_USER}"
echo_info "DEV_SYS group: ${DEV_SYS_GROUP}"
echo_info "DEV_SYS home directory: ${DEV_SYS_HOME_DIR}"

# Make installations non-interactive.
readonly DEBIAN_FRONTEND_VAR="DEBIAN_FRONTEND=noninteractive"
export ${DEBIAN_FRONTEND_VAR}
readonly APT_GET_OPTIONS="--yes --option Dpkg::Options::=--force-confdef --option Dpkg::Options::=--force-confold"

# Do not buffer Python stdout.
export PYTHONUNBUFFERED=TRUE

# Create the dev-sys assets directory.
readonly ASSETS_DIR=${DEV_SYS_HOME_DIR}/.dev-sys
create_dir_with_mode_user_group ${ASSET_DIR_MODE} ${DEV_SYS_USER} ${DEV_SYS_GROUP} ${ASSETS_DIR}

# Create the script assets directory.
readonly SCRIPT_ASSETS_DIR=${ASSETS_DIR}/scripts
create_dir_with_mode_user_group ${ASSET_DIR_MODE} ${DEV_SYS_USER} ${DEV_SYS_GROUP} ${SCRIPT_ASSETS_DIR}

echo_info "Checking dependencies ..."
check_program ssh
check_program ssh-keygen
check_program ssh-keyscan

# Create the SSH directory.
readonly SSH_DIR=${DEV_SYS_HOME_DIR}/.ssh
create_dir_with_mode_user_group u+rwx,go-rwx ${DEV_SYS_USER} ${DEV_SYS_GROUP} ${SSH_DIR}

# Create the SSH assets directory.
readonly SSH_ASSETS_DIR=${ASSETS_DIR}/ssh
create_dir_with_mode_user_group ${ASSET_DIR_MODE} ${DEV_SYS_USER} ${DEV_SYS_GROUP} ${SSH_ASSETS_DIR}

# Create the SSH keys used to run commands as the dev-sys user.
readonly SSH_KEY_BASENAME=id_dev-sys
readonly SSH_PRIVATE_KEY_FILE=${SSH_ASSETS_DIR}/${SSH_KEY_BASENAME}
readonly SSH_PUBLIC_KEY_FILE=${SSH_ASSETS_DIR}/${SSH_KEY_BASENAME}.pub
if [ ! -f ${SSH_PRIVATE_KEY_FILE} ]; then
	echo_info "Creating new SSH keys for use by dev-sys ..."
	ssh-keygen -C ${SSH_KEY_BASENAME} -f ${SSH_PRIVATE_KEY_FILE} -N ""
	set_mode_user_group u+rw-x,go-rwx ${DEV_SYS_USER} ${DEV_SYS_GROUP} ${SSH_PRIVATE_KEY_FILE}
	set_mode_user_group u+rw-x,go-rwx ${DEV_SYS_USER} ${DEV_SYS_GROUP} ${SSH_PUBLIC_KEY_FILE}
fi
readonly SSH_PUBLIC_KEY_CONTENTS=$(cat ${SSH_PUBLIC_KEY_FILE})
readonly SSH_AUTHORIZED_KEYS_FILE=${SSH_DIR}/authorized_keys
if [ ! -f ${SSH_AUTHORIZED_KEYS_FILE} ]; then
	echo_info "Creating ${SSH_AUTHORIZED_KEYS_FILE} ..."
	touch ${SSH_AUTHORIZED_KEYS_FILE}
	set_mode_user_group u+rw-x,go-rwx ${DEV_SYS_USER} ${DEV_SYS_GROUP} ${SSH_AUTHORIZED_KEYS_FILE}
fi
grep -qFx "${SSH_PUBLIC_KEY_CONTENTS}" ${SSH_AUTHORIZED_KEYS_FILE}
if [ ${?} -ne 0 ]; then
	# If the file does not end with a LF, add one so that the new key is not appended to the last line.
	if [ -n "$(tail -c 1 ${SSH_AUTHORIZED_KEYS_FILE})" ]; then
		echo_info "Adding the missing newline to ${SSH_AUTHORIZED_KEYS_FILE} ..."
		echo >> ${SSH_AUTHORIZED_KEYS_FILE}
	fi
	echo_info "Adding the dev-sys SSH public key to ${SSH_AUTHORIZED_KEYS_FILE} ..."
	echo "${SSH_PUBLIC_KEY_CONTENTS}" >> ${SSH_AUTHORIZED_KEYS_FILE}
fi

# Adds 127.0.0.1 to this user's known_hosts file.
# This allows this script to SSH to 127.0.0.1 without being prompted to confirm the host's authenticity.
readonly SSH_KNOWN_HOSTS_FILE=${HOME}/.ssh/known_hosts
if [ ! -f ${SSH_KNOWN_HOSTS_FILE} ]; then
	echo_info "Creating ${SSH_KNOWN_HOSTS_FILE} ..."
	touch ${SSH_KNOWN_HOSTS_FILE}
	set_mode use_sudo u+rw-x,go-rwx ${SSH_KNOWN_HOSTS_FILE}
fi
ssh-keygen -F 127.0.0.1 -f ${SSH_KNOWN_HOSTS_FILE} >/dev/null 2>&1
if [ ${?} -ne 0 ]; then
	# If the file does not end with a LF, add one so that the new entries are not appended to the last line.
	if [ -n "$(tail -c 1 ${SSH_KNOWN_HOSTS_FILE})" ]; then
		echo_info "Adding the missing newline to ${SSH_KNOWN_HOSTS_FILE} ..."
		echo >> ${SSH_KNOWN_HOSTS_FILE}
	fi
	echo_info "Adding 127.0.0.1 to ${SSH_KNOWN_HOSTS_FILE} ..."
	ssh-keyscan -H 127.0.0.1 >> ${SSH_KNOWN_HOSTS_FILE} 2>/dev/null
	ssh-keygen -F 127.0.0.1 -f ${SSH_KNOWN_HOSTS_FILE} >/dev/null 2>&1
	if [ ${?} -ne 0 ]; then
		echo_error_and_exit "Failed to add 127.0.0.1 to ${SSH_KNOWN_HOSTS_FILE}"
	fi
fi

echo_info "Checking SSH connectivity to the local host ..."
ssh ${DEV_SYS_USER}@127.0.0.1 -i ${SSH_PRIVATE_KEY_FILE} echo Success || exit 1

readonly INSTALLATION_MANIFEST_FILE=${ASSETS_DIR}/installation-manifest.txt

if [ ! -f ${INSTALLATION_MANIFEST_FILE} ]; then
	echo_info "Creating ${INSTALLATION_MANIFEST_FILE} ..."
	touch ${INSTALLATION_MANIFEST_FILE}
	set_mode_user_group ${ASSET_FILE_MODE} ${DEV_SYS_USER} ${DEV_SYS_GROUP} ${INSTALLATION_MANIFEST_FILE}
fi

echo_info "Running apt-get update ..."
retry_if_fail sudo ${DEBIAN_FRONTEND_VAR} apt-get update ${APT_GET_OPTIONS}

echo_info "Running apt-get upgrade ..."
retry_if_fail sudo ${DEBIAN_FRONTEND_VAR} apt-get upgrade ${APT_GET_OPTIONS}

dpkg-query -W -f='${Status}' software-properties-common 2>/dev/null | grep -qFx "install ok installed"
if [ ${?} -ne 0 ]; then
	echo_info "Installing software-properties-common ..."
	retry_if_fail sudo ${DEBIAN_FRONTEND_VAR} apt-get install software-properties-common ${APT_GET_OPTIONS}

	add_to_manifest software-properties-common
fi

type -P curl >/dev/null
if [ ${?} -ne 0 ]; then
	echo_info "Installing curl ..."
	retry_if_fail sudo ${DEBIAN_FRONTEND_VAR} apt-get install curl ${APT_GET_OPTIONS}

	add_to_manifest curl
fi

# If ANSIBLE_DEV_SYS_DIR is set, then assume that ansible-dev-sys is being managed by the host.
if [ ! -z "${ANSIBLE_DEV_SYS_DIR}" ]; then
	readonly ANSIBLE_DEV_SYS_MANAGED_EXTERNALLY=true
	readonly ANSIBLE_DEV_SYS_DIR
else
	readonly ANSIBLE_DEV_SYS_MANAGED_EXTERNALLY=false
	readonly ANSIBLE_DEV_SYS_DIR=${ASSETS_DIR}/ansible-dev-sys
fi

# Save the ansible-dev-sys variables into a script for later use.
readonly ANSIBLE_DEV_SYS_VARS_SCRIPT=${SCRIPT_ASSETS_DIR}/ansible-dev-sys-vars.sh
echo_info "Creating ${ANSIBLE_DEV_SYS_VARS_SCRIPT} ..."
cat << EOF >| ${ANSIBLE_DEV_SYS_VARS_SCRIPT}
#!/usr/bin/env bash
ansible_dev_sys_managed_externally=${ANSIBLE_DEV_SYS_MANAGED_EXTERNALLY}
ansible_dev_sys_dir=${ANSIBLE_DEV_SYS_DIR}
EOF
if [ ! -z "${ANSIBLE_DEV_SYS_VERSION}" ]; then
	echo "ansible_dev_sys_version=${ANSIBLE_DEV_SYS_VERSION}" >> ${ANSIBLE_DEV_SYS_VARS_SCRIPT}
fi
set_mode_user_group ${ASSET_SCRIPT_MODE} ${DEV_SYS_USER} ${DEV_SYS_GROUP} ${ANSIBLE_DEV_SYS_VARS_SCRIPT}

# If BASH_ENVIRONMENT_DIR is set, then assume that bash-environment is being managed by the host.
if [ ! -z "${BASH_ENVIRONMENT_DIR}" ]; then
	readonly BASH_ENVIRONMENT_MANAGED_EXTERNALLY=true
	readonly BASH_ENVIRONMENT_DIR
else
	readonly BASH_ENVIRONMENT_MANAGED_EXTERNALLY=false
	readonly BASH_ENVIRONMENT_DIR=${ASSETS_DIR}/bash-environment
fi

# Save the bash-environment variables into a script for later use.
readonly BASH_ENVIRONMENT_VARS_SCRIPT=${SCRIPT_ASSETS_DIR}/bash-environment-vars.sh
echo_info "Creating ${BASH_ENVIRONMENT_VARS_SCRIPT} ..."
cat << EOF >| ${BASH_ENVIRONMENT_VARS_SCRIPT}
#!/usr/bin/env bash
bash_environment_managed_externally=${BASH_ENVIRONMENT_MANAGED_EXTERNALLY}
bash_environment_dir=${BASH_ENVIRONMENT_DIR}
EOF
if [ ! -z "${BASH_ENVIRONMENT_VERSION}" ]; then
	echo "bash_environment_version=${BASH_ENVIRONMENT_VERSION}" >> ${BASH_ENVIRONMENT_VARS_SCRIPT}
fi
set_mode_user_group ${ASSET_SCRIPT_MODE} ${DEV_SYS_USER} ${DEV_SYS_GROUP} ${BASH_ENVIRONMENT_VARS_SCRIPT}

# If ansible-dev-sys does not exist, then download a temporary copy of its dev-sys.sh.
if [ ! -d ${ANSIBLE_DEV_SYS_DIR} ]; then
	# Download dev-sys.sh to the assets directory.
	# If ANSIBLE_DEV_SYS_VERSION is not set, then use HEAD, which is the latest commit on the default branch.
	readonly DEV_SYS_CURL_OPTIONS="--location --silent --show-error --fail"
	readonly DEV_SYS_BASE_URL=https://raw.githubusercontent.com/neilluna/ansible-dev-sys
	readonly DEV_SYS_URL=${DEV_SYS_BASE_URL}/${ANSIBLE_DEV_SYS_VERSION:-HEAD}/dev-sys.sh
	readonly TMP_ASSETS_DEV_SYS_SCRIPT=${SCRIPT_ASSETS_DIR}/dev-sys.sh
	echo_info "Downloading ${DEV_SYS_URL} to ${TMP_ASSETS_DEV_SYS_SCRIPT} ..."
	retry_if_fail curl ${DEV_SYS_CURL_OPTIONS} ${DEV_SYS_URL} --output ${TMP_ASSETS_DEV_SYS_SCRIPT}
	set_mode_user_group ${ASSET_SCRIPT_MODE} ${DEV_SYS_USER} ${DEV_SYS_GROUP} ${TMP_ASSETS_DEV_SYS_SCRIPT}
	readonly DEV_SYS_SCRIPT=${TMP_ASSETS_DEV_SYS_SCRIPT}
else
	readonly DEV_SYS_SCRIPT=${ANSIBLE_DEV_SYS_DIR}/dev-sys.sh
	set_mode_user_group u+x ${DEV_SYS_USER} ${DEV_SYS_GROUP} ${DEV_SYS_SCRIPT}
fi

# Run dev-sys.sh.
readonly SSH_CMD="ssh ${DEV_SYS_USER}@127.0.0.1 -i ${SSH_PRIVATE_KEY_FILE} ${DEV_SYS_SCRIPT} ${ANSIBLE_DEV_SYS_TAGS}"
echo_info "Running ${DEV_SYS_SCRIPT} as ${DEV_SYS_USER} ..."
${SSH_CMD} || exit 1

if [ ! -z "${TMP_ASSETS_DEV_SYS_SCRIPT}" ]; then
	# Echo a color reset and a newline to cleanly terminate the output of dev-sys.sh.
	echo -e "${RESET}"
	echo_info "Removing ${TMP_ASSETS_DEV_SYS_SCRIPT} ..."
	rm -f ${TMP_ASSETS_DEV_SYS_SCRIPT}
fi

exit 0
