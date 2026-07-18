property lastAction : ""

on run
	set appPath to POSIX path of (path to me)
	set helperPath to appPath & "Contents/Resources/bluetooth_audio_status.sh"

	repeat
		try
			set statusText to do shell script quoted form of helperPath
		on error errMsg
			set statusText to "Status check failed: " & errMsg
		end try

		if lastAction is not "" then
			set statusText to statusText & return & return & "Last action: " & lastAction
		end if

		set answer to display dialog statusText with title "Bluetooth Audio Status" buttons {"Close", "Repair", "Refresh"} default button "Refresh" with icon note
		set chosenButton to button returned of answer

		if chosenButton is "Close" then
			exit repeat
		else if chosenButton is "Repair" then
			try
				set lastAction to do shell script quoted form of helperPath & " --repair"
				delay 1
			on error errMsg
				set lastAction to errMsg
			end try
		else
			set lastAction to "Refreshed"
		end if
	end repeat
end run
