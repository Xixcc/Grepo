extends Node
## Networking wrapper. The host is authoritative: it owns the economy, trees and oxygen,
## clients send requests and receive state. Single-player runs as an offline "host".
## Dev builds connect by IP (ENet); the Steam build will swap in steam-multiplayer-peer.

signal peer_joined(id: int)
signal peer_left(id: int)
signal connection_failed

const DEFAULT_PORT := 24570
const MAX_PLAYERS := 4


func _ready() -> void:
	multiplayer.peer_connected.connect(func(id: int) -> void: peer_joined.emit(id))
	multiplayer.peer_disconnected.connect(func(id: int) -> void: peer_left.emit(id))
	multiplayer.connection_failed.connect(func() -> void: connection_failed.emit())


func start_offline() -> void:
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()


func host(port: int = DEFAULT_PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_PLAYERS - 1)
	if err == OK:
		multiplayer.multiplayer_peer = peer
	return err


func join(address: String, port: int = DEFAULT_PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err == OK:
		multiplayer.multiplayer_peer = peer
	return err


func is_authority() -> bool:
	return multiplayer.is_server()


func is_online() -> bool:
	return not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)


func local_id() -> int:
	return multiplayer.get_unique_id()
