class_name UpdateKey
extends RefCounted
## The public half of the release key: the game takes an update only when its list of files is signed with the private half
## (core/update/update_feed.gd). tools/package/make_update_key.sh makes the pair and writes this file; the private half
## stays on the maintainer's computer and is never committed. Empty = updates are off in this build: no question, no check.
## Replacing the key cuts off every installed version: they only trust the key they were built with.

const PEM := "-----BEGIN PUBLIC KEY-----\nMIIBojANBgkqhkiG9w0BAQEFAAOCAY8AMIIBigKCAYEAovVWXxG10AYcrxdbK3xw\n1RaOcS+z43X3nuyMRQZy1IkLX0Vb3bBrcaaCEYT/CPp/8tPFXBqVrAWNUAigwu8N\nLqqQNPKLoYA06Z/y1QTqg5tX6Bl21tL7xdAR4PtUoE+JykgHcANj7Po/w50lsEG7\nR6NvVw1xUsR7QBSaxYiY9TA99BAIOXMwXgDRhgqUpKRgfctlcEQtdRjPavjqi6oD\nRs5M0mMuSX7fZqvFnFAu72aDIDR5xPc+UiXtoixVWdhRRHsfA+O/NCUEwjTWxVbg\nz1hRfi8wSI83yusIPOXpRTvBabuCyb67MgMDMdrgOKGvhizp7OxZoaSsOxms4QJq\nURYC7qOJvvF+AAufR7HGSN34qq7ABh2wkb7dk5ZKtC/tAwAZG55K7xqdEXURqLyf\nARBl7g6dx/yCzzChqu7XGmb2HTimpzUc8A8w5Qz8Kurqh6bPNKLRjmcilwxdkpcO\nUeHwRdQFgEWwEUoKz1dPfTe3VIotwxCilslXTiYMl8hhAgMBAAE=\n-----END PUBLIC KEY-----\n"
