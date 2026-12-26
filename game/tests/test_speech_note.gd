extends Node
## The Options note about a missing voice (SpeechService.missing_note).


## The note names the command of the player's own distribution. Before: apt for everyone, also on Fedora.
func test_speech_note_fits_the_distribution() -> String:
	for c in [["NAME=\"Fedora Linux\"\nID=fedora\nVERSION_ID=45", "dnf install speech-dispatcher speech-dispatcher-espeak-ng"],
			["ID=\"rocky\"\nID_LIKE=\"rhel centos fedora\"", "dnf install"], ["ID=ubuntu\nID_LIKE=debian", "apt install speech-dispatcher espeak-ng"],
			["ID=arch", "pacman -S"], ["", "apt install"], ["ID=other", "apt install"]]:
		if not SpeechService.missing_note(c[0]).contains(c[1]):
			return "%s should get '%s': %s" % [c[0], c[1], SpeechService.missing_note(c[0])]
	return ""
