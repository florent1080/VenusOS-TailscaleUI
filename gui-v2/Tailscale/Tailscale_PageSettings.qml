/*
** VenusOS-TailscaleUI: the "Tailscale" page, under Settings > Integrations > UI Plugins > Tailscale.
**
** Tailscale itself runs in kwindrem's TailscaleGX package. This page only shows and edits the D-Bus
** values TailscaleGX publishes, the same ones as its GUI v1 page (PageSettingsTailscaleGX.qml):
**   - com.victronenergy.tailscaleGX: /State, /Ip1, /Ip2, /HostName, /TailnetName, /KeyExpiry,
**     /LoginLink, /LoginServerUrl, /ActiveConnections, /TailscaleClientVersion,
**     /TailscaleAvailableVersion, and /GuiCommand ("logout", "clientUpdate");
**   - com.victronenergy.settings /Settings/Services/Tailscale: Enabled, AutoUpdateClient,
**     CustomArguments, LoginServer, AuthKey.
** Everything goes through D-Bus paths, so the page works the same on the GX display and in the
** remote console (MQTT: tailscaleGX has /DeviceInstance 0).
** Written for the plugin API of gui-v2 1.3.x (Venus OS v3.85 and v3.86): Victron.VenusOS types and a
** Page, as gui-v2's examples/SimpleTrExample. gui-v2 1.4.3 and later have a new plugin API
** (Victron.GuiPlugins) and would refuse this page: the build sets maxRequiredVersion so that they
** skip the plugin instead.
*/

import QtQuick
import QtQuick.Templates as T
import Victron.VenusOS

Page {
	id: root

	readonly property string bindPrefix: BackendConnection.serviceUidForType("tailscaleGX")
	readonly property string settingsPrefix: Global.systemSettings.serviceUid + "/Settings/Services/Tailscale"

	// TailscaleGX-control states (TailscaleGX-control.py)
	readonly property int stateConnected: 100
	readonly property int stateLoginWait: 9
	readonly property int stateUpdating: 21
	readonly property string exitNodeArgument: "--advertise-exit-node=true"

	readonly property bool running: stateItem.valid
	readonly property int clientState: stateItem.valid ? stateItem.value : 0
	readonly property bool serviceEnabled: enabledItem.valid && enabledItem.value === 1
	readonly property bool connected: running && serviceEnabled && clientState === stateConnected
	readonly property string loginLink: loginLinkItem.valid ? loginLinkItem.value : ""
	readonly property string loginServerUrl: loginServerUrlItem.valid ? loginServerUrlItem.value : ""
	readonly property string availableVersion: availableVersionItem.valid ? availableVersionItem.value : ""
	readonly property string customArguments: customArgumentsItem.valid ? customArgumentsItem.value : ""
	readonly property bool hasAuthKey: authKeyItem.valid && authKeyItem.value !== ""
	readonly property bool autoUpdateWaiting: autoUpdateItem.valid && autoUpdateItem.value === 1
		&& availableVersion !== "" && activeConnectionsItem.valid && activeConnectionsItem.value > 0

	// "2027-02-19" -> "19/02/2027"
	function day(iso) {
		if (!iso || iso.length < 10) {
			return iso
		}
		const parts = iso.substring(0, 10).split("-")
		return parts[2] + "/" + parts[1] + "/" + parts[0]
	}

	function stateText() {
		if (!running) {
			//% "TailscaleGX not running"
			return qsTrId("tailscale_state_not_running")
		}
		if (!serviceEnabled) {
			//% "Off"
			return qsTrId("tailscale_state_off")
		}
		switch (clientState) {
		case 0:
			return "--"
		case 1:
		case 2:
			//% "Starting"
			return qsTrId("tailscale_state_starting")
		case 3:
			//% "Client stopped"
			return qsTrId("tailscale_state_client_stopped")
		case 4:
			//% "Logged out"
			return qsTrId("tailscale_state_logged_out")
		case 5:
		case 6:
			//% "Waiting for the server"
			return qsTrId("tailscale_state_wait_server")
		case 7:
		case 13:
			//% "Waiting for the client"
			return qsTrId("tailscale_state_wait_client")
		case 8:
			//% "Logging in"
			return qsTrId("tailscale_state_logging_in")
		case stateLoginWait:
			if (loginLink === "") {
				return qsTrId("tailscale_state_wait_server")
			}
			//% "Waiting for login"
			return qsTrId("tailscale_state_wait_login")
		case 10:
			//% "Cannot connect"
			return qsTrId("tailscale_state_in_use")
		case 11:
			//% "Needs authorization"
			return qsTrId("tailscale_state_mach_auth")
		case 12:
			//% "Offline"
			return qsTrId("tailscale_state_offline")
		case stateUpdating:
			//% "Updating the client"
			return qsTrId("tailscale_state_updating")
		case 22:
			//% "Client already up to date"
			return qsTrId("tailscale_state_no_update_needed")
		case 23:
			//% "Client updated"
			return qsTrId("tailscale_state_updated")
		case 28:
		case 29:
			//% "Client update failed"
			return qsTrId("tailscale_state_update_failed")
		case 99:
			//% "Initializing"
			return qsTrId("tailscale_state_init")
		case stateConnected:
			//% "Connected"
			return qsTrId("tailscale_state_connected")
		case 201:
			//% "Server not responding"
			return qsTrId("tailscale_state_server_error")
		case 202:
			//% "Client cannot connect"
			return qsTrId("tailscale_state_client_error")
		case 203:
			//% "Client not responding"
			return qsTrId("tailscale_state_client_timeout")
		case 204:
			//% "Login server not responding"
			return qsTrId("tailscale_state_login_fail")
		default:
			//% "Unknown state (%1)"
			return qsTrId("tailscale_state_unknown").arg(clientState)
		}
	}

	function stateCaption() {
		if (!running) {
			//% "Tailscale runs in the TailscaleGX package: install it, or check that it is enabled in the package manager."
			return qsTrId("tailscale_caption_not_running")
		}
		if (!serviceEnabled) {
			//% "Remote connections through Tailscale are not accepted."
			return qsTrId("tailscale_caption_off")
		}
		switch (clientState) {
		case stateConnected:
			//% "Accepting remote connections."
			return qsTrId("tailscale_caption_connected")
		case 4:
			//% "This GX device is logged out of Tailscale."
			return qsTrId("tailscale_caption_logged_out")
		case 5:
		case 6:
			//% "Login server: %1"
			return loginServerUrl !== "" ? qsTrId("tailscale_caption_login_server").arg(loginServerUrl) : ""
		case stateLoginWait:
			//% "Connect this GX device to your Tailscale account with the link below."
			return loginLink !== "" ? qsTrId("tailscale_caption_login")
				: (loginServerUrl !== "" ? qsTrId("tailscale_caption_login_server").arg(loginServerUrl) : "")
		case 10:
			//% "This GX device may be logged in to another tailnet."
			return qsTrId("tailscale_caption_in_use")
		case 11:
			//% "Approve this device in the Tailscale admin console."
			return qsTrId("tailscale_caption_mach_auth")
		case 12:
		case 202:
		case 29:
			//% "Check the internet connection."
			return qsTrId("tailscale_caption_check_internet")
		case 28:
			//% "Not enough space on /data."
			return qsTrId("tailscale_caption_no_space")
		case 201:
			if (loginServerUrl !== "" && hasAuthKey) {
				//% "Check the internet connection, the login server and the auth key."
				return qsTrId("tailscale_caption_check_server_key")
			} else if (loginServerUrl !== "") {
				//% "Check the internet connection and the login server."
				return qsTrId("tailscale_caption_check_server")
			} else if (hasAuthKey) {
				//% "Check the internet connection and the auth key."
				return qsTrId("tailscale_caption_check_key")
			}
			return qsTrId("tailscale_caption_check_internet")
		case 204:
			return loginServerUrl !== "" ? qsTrId("tailscale_caption_check_server") : qsTrId("tailscale_caption_check_internet")
		default:
			return ""
		}
	}

	//% "Tailscale"
	title: qsTrId("tailscale_title")
	// the Integrations page opens the plugin page with the plugin's name as its title
	Component.onCompleted: title = qsTrId("tailscale_title")

	VeQuickItem { id: stateItem; uid: root.bindPrefix + "/State" }
	VeQuickItem { id: loginLinkItem; uid: root.bindPrefix + "/LoginLink" }
	VeQuickItem { id: loginServerUrlItem; uid: root.bindPrefix + "/LoginServerUrl" }
	VeQuickItem { id: availableVersionItem; uid: root.bindPrefix + "/TailscaleAvailableVersion" }
	VeQuickItem { id: activeConnectionsItem; uid: root.bindPrefix + "/ActiveConnections" }
	VeQuickItem { id: commandItem; uid: root.bindPrefix + "/GuiCommand" }
	VeQuickItem { id: enabledItem; uid: root.settingsPrefix + "/Enabled" }
	VeQuickItem { id: autoUpdateItem; uid: root.settingsPrefix + "/AutoUpdateClient" }
	VeQuickItem { id: customArgumentsItem; uid: root.settingsPrefix + "/CustomArguments" }
	VeQuickItem { id: authKeyItem; uid: root.settingsPrefix + "/AuthKey" }

	GradientListView {
		model: VisibleItemModel {
			ListSwitch {
				//% "Remote access via Tailscale"
				text: qsTrId("tailscale_enable")
				dataItem.uid: root.settingsPrefix + "/Enabled"
				preferredVisible: root.running && dataItem.valid
				// turning it off cuts every Tailscale connection: ask first
				updateDataOnClick: false
				onClicked: {
					if (checked) {
						Global.dialogLayer.open(confirmDisableComponent)
					} else {
						dataItem.setValue(1)
					}
				}

				Component {
					id: confirmDisableComponent

					ModalWarningDialog {
						//% "Turn Tailscale off?"
						title: qsTrId("tailscale_disable_question")
						//% "Remote access through Tailscale stops until it is turned on again from this GX device."
						description: qsTrId("tailscale_disable_description")
						dialogDoneOptions: VenusOS.ModalDialog_DoneOptions_OkAndCancel
						onClosed: {
							if (result === T.Dialog.Accepted) {
								enabledItem.setValue(0)
							}
						}
					}
				}
			}

			ListText {
				//% "Status"
				text: qsTrId("tailscale_status")
				secondaryText: root.stateText()
				caption: root.stateCaption()
			}

			ListLink {
				//% "Log in to Tailscale"
				text: qsTrId("tailscale_login")
				url: root.loginLink
				preferredVisible: root.running && root.serviceEnabled && root.clientState === root.stateLoginWait
					&& root.loginLink !== ""
			}

			SettingsListHeader {
				//% "This GX device"
				text: qsTrId("tailscale_this_device")
				preferredVisible: root.connected
			}

			ListText {
				//% "Host name"
				text: qsTrId("tailscale_host_name")
				dataItem.uid: root.bindPrefix + "/HostName"
				preferredVisible: root.connected && dataItem.valid && dataItem.value !== ""
			}

			ListText {
				//% "IPv4 address"
				text: qsTrId("tailscale_ipv4")
				dataItem.uid: root.bindPrefix + "/Ip1"
				preferredVisible: root.connected && dataItem.valid && dataItem.value !== ""
			}

			ListText {
				//% "IPv6 address"
				text: qsTrId("tailscale_ipv6")
				dataItem.uid: root.bindPrefix + "/Ip2"
				preferredVisible: root.connected && dataItem.valid && dataItem.value !== ""
			}

			ListText {
				//% "Tailnet"
				text: qsTrId("tailscale_tailnet")
				dataItem.uid: root.bindPrefix + "/TailnetName"
				preferredVisible: root.connected && dataItem.valid && dataItem.value !== ""
			}

			ListText {
				//% "Login server"
				text: qsTrId("tailscale_login_server")
				secondaryText: root.loginServerUrl
				preferredVisible: root.connected && root.loginServerUrl !== ""
			}

			ListText {
				//% "Key expiry"
				text: qsTrId("tailscale_key_expiry")
				dataItem.uid: root.bindPrefix + "/KeyExpiry"
				//% "Never"
				secondaryText: dataItem.valid && dataItem.value !== "" ? root.day(dataItem.value) : qsTrId("tailscale_never")
				//% "Once the key has expired, this GX device leaves the tailnet until someone logs it in again on site."
				caption: dataItem.valid && dataItem.value !== "" ? qsTrId("tailscale_key_expiry_caption") : ""
				preferredVisible: root.connected && dataItem.valid
			}

			ListText {
				//% "Active connections"
				text: qsTrId("tailscale_active_connections")
				dataItem.uid: root.bindPrefix + "/ActiveConnections"
				preferredVisible: root.connected && dataItem.valid
			}

			ListButton {
				//% "Log out of the tailnet"
				text: qsTrId("tailscale_logout")
				//% "Log out"
				secondaryText: qsTrId("tailscale_logout_button")
				preferredVisible: root.connected && commandItem.valid
				onClicked: Global.dialogLayer.open(confirmLogoutComponent)

				Component {
					id: confirmLogoutComponent

					ModalWarningDialog {
						//% "Log out of Tailscale?"
						title: qsTrId("tailscale_logout_question")
						//% "Remote access through Tailscale stops until this GX device is logged in again: from its screen (QR code) or with an auth key."
						description: qsTrId("tailscale_logout_description")
						dialogDoneOptions: VenusOS.ModalDialog_DoneOptions_OkAndCancel
						onClosed: {
							if (result === T.Dialog.Accepted) {
								commandItem.setValue("logout")
							}
						}
					}
				}
			}

			SettingsListHeader {
				//% "Tailscale client"
				text: qsTrId("tailscale_client")
				preferredVisible: root.running
			}

			ListText {
				//% "Version"
				text: qsTrId("tailscale_version")
				dataItem.uid: root.bindPrefix + "/TailscaleClientVersion"
				//% "Version %1 available"
				caption: root.availableVersion !== "" ? qsTrId("tailscale_version_available").arg(root.availableVersion)
					//% "Up to date"
					: qsTrId("tailscale_up_to_date")
				preferredVisible: root.running && dataItem.valid && dataItem.value !== ""
			}

			ListButton {
				//% "Update the client"
				text: qsTrId("tailscale_update")
				//% "Update to %1"
				secondaryText: qsTrId("tailscale_update_button").arg(root.availableVersion)
				preferredVisible: root.running && root.serviceEnabled && root.availableVersion !== ""
					&& root.clientState !== root.stateUpdating && commandItem.valid
				onClicked: Global.dialogLayer.open(confirmUpdateComponent)

				Component {
					id: confirmUpdateComponent

					ModalWarningDialog {
						//% "Update the Tailscale client?"
						title: qsTrId("tailscale_update_question")
						//% "The client restarts: remote access through Tailscale stops for about a minute."
						description: qsTrId("tailscale_update_description")
						dialogDoneOptions: VenusOS.ModalDialog_DoneOptions_OkAndCancel
						onClosed: {
							if (result === T.Dialog.Accepted) {
								commandItem.setValue("clientUpdate")
							}
						}
					}
				}
			}

			ListSwitch {
				//% "Automatic updates"
				text: qsTrId("tailscale_auto_update")
				dataItem.uid: root.settingsPrefix + "/AutoUpdateClient"
				//% "Waiting for every connection to close before updating."
				caption: root.autoUpdateWaiting ? qsTrId("tailscale_auto_update_waiting")
					//% "Installs each new stable version, once no connection is active."
					: qsTrId("tailscale_auto_update_caption")
				preferredVisible: root.running && dataItem.valid
			}

			SettingsListHeader {
				//% "Settings"
				text: qsTrId("tailscale_settings")
				preferredVisible: root.running
			}

			ListSwitch {
				//% "Exit node"
				text: qsTrId("tailscale_exit_node")
				dataItem.uid: root.settingsPrefix + "/CustomArguments"
				valueTrue: root.exitNodeArgument
				valueFalse: ""
				//% "Lets the other devices of the tailnet reach the internet through this GX device, once approved in the admin console."
				caption: qsTrId("tailscale_exit_node_caption")
				// only while the custom arguments hold nothing else
				preferredVisible: root.running && dataItem.valid
					&& (root.customArguments === "" || root.customArguments === root.exitNodeArgument)
			}

			ListTextField {
				//% "Custom arguments"
				text: qsTrId("tailscale_custom_arguments")
				dataItem.uid: root.settingsPrefix + "/CustomArguments"
				//% "None"
				placeholderText: qsTrId("tailscale_none")
				//% "Added to the tailscale up command."
				caption: qsTrId("tailscale_custom_arguments_caption")
				preferredVisible: root.running && dataItem.valid
			}

			ListTextField {
				//% "Login server"
				text: qsTrId("tailscale_login_server_setting")
				dataItem.uid: root.settingsPrefix + "/LoginServer"
				placeholderText: "Tailscale"
				//% "Another control server, such as Headscale. Empty: Tailscale's own."
				caption: qsTrId("tailscale_login_server_caption")
				preferredVisible: root.running && dataItem.valid
			}

			ListTextField {
				//% "Auth key"
				text: qsTrId("tailscale_auth_key")
				dataItem.uid: root.settingsPrefix + "/AuthKey"
				echoMode: TextInput.Password
				//% "None"
				placeholderText: qsTrId("tailscale_none_key")
				//% "Optional: logs this GX device in without the QR code. Create it in the Tailscale admin console."
				caption: qsTrId("tailscale_auth_key_caption")
				preferredVisible: root.running && dataItem.valid
			}

			PrimaryListLabel {
				//% "Tailscale runs in kwindrem's TailscaleGX package. This page shows its status and edits its settings."
				text: qsTrId("tailscale_footer")
			}
		}
	}
}
