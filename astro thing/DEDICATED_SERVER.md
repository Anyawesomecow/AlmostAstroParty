# Dedicated server

The project can run a headless Godot process as the authoritative multiplayer server. It does not create a player for the server process; players connect from normal game clients. At least two players must be connected, and any player in the lobby can start the match.

## Run the server

Install Godot 4.7 on a machine with a public IP address, copy the project to it, then run:

```sh
godot --headless --path /path/to/astro-thing -- --dedicated-server
```

Keep the process running. Allow inbound **UDP port 27015** in the machine firewall and the hosting provider's network rules. Do not expose TCP for this game port.

On Windows, use the same arguments with `godot.exe` and a quoted Windows project path.

## Connect players

Players launch the normal game, choose **Start**, enter the server's public IP address or hostname, and choose **Join Game**. Once at least two players are in the character-selection lobby, any player can press **Start Game**.

The server currently supports four playable colors, so a match supports up to four players.

There is currently no account or invite-code authentication. Anyone who can reach the server port can attempt to join.
