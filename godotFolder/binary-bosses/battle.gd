extends Control

#@onready var attackSound = $attackSound

#used to tell the system when a textbox has been closed
signal textbox_closed

# Vars for health values
var current_player_health = 0
var current_enemy_health = 0

# Vars for the opponent model
var past_player_moves = []
var past_comp_moves = []
var past_round_results = []
var action_scores = {
	"attack": 0,
	"parry": 0,
	"magic": 0
	}
var transition_scores = { #for the markov chain
	"attack": {"attack": 0, "parry": 0, "magic": 0},
	"parry": {"attack": 0, "parry": 0, "magic": 0},
	"magic": {"attack": 0, "parry": 0, "magic": 0}
}
	
# control number of games
var game_counter = 0

func _ready():
	$TextBox.hide()
	$PlayerContatiner/BattleTextBox.hide()
	set_health($EnemyContatiner/EnemyHealthBar, State.enemy_current_health, State.enemy_max_health)
	set_health($PlayerContatiner/HBoxContainer/PlayerHealthBar, State.player_current_health, State.player_max_health)
	current_enemy_health = State.enemy_current_health
	current_player_health = State.player_current_health

func _input(event):
	if Input.is_key_pressed(KEY_ESCAPE):
		get_tree().quit()
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): #and $TextBox.visible:
		$TextBox.hide()
		$PlayerContatiner/BattleTextBox.hide()
		$PlayerContatiner.show()
		$PlayerContatiner/HBoxContainer2.show()
		emit_signal("textbox_closed")

func display_battle_text(text):
	$PlayerContatiner/HBoxContainer2.hide()
	$PlayerContatiner/BattleTextBox.show()
	$PlayerContatiner/BattleTextBox/Label.text = text

func display_text(text):
	$PlayerContatiner.hide()
	$TextBox.show()
	$TextBox/Label.text = text

func set_health(progress_bar, health, max_health):
	progress_bar.value = health
	progress_bar.max_value = max_health
	progress_bar.get_node("Label").text = "HP: %d/%d" % [health, max_health]


func _on_attack_pressed() -> void:
	enemy_turn("attack")

func _on_parry_pressed() -> void:
	enemy_turn("parry")

func _on_magic_pressed() -> void:
	enemy_turn("magic")

func enemy_turn(player_move):
	var moves = ["attack", "parry", "magic"]
	var optimal_counters = ["parry", "magic", "attack"]
	var enemy_move = ""
	var predicted_move = ""
	
	if len(past_player_moves) == 0: #if first round, go w/random
		predicted_move = moves[randi_range(0, 2)]
	else:
		var previous_move = past_player_moves[-1]
		
		# select most optimal option
		var max_val = 0
		var candidates = []
		
		for move in moves:
			var score = transition_scores[previous_move][move]
			if score > max_val:
				max_val = score
				candidates = [move]
			elif score == max_val:
				candidates.append(move)
		
		# if we have observed the tranisition, randomly choose between the best candidates
		if len(candidates) > 0:
			predicted_move = candidates[randi_range(0, candidates.size() - 1)]
		else: # if no observations for the transition, use frequency
			max_val = -INF
			for key in action_scores:
				if action_scores[key] > max_val:
					max_val = action_scores[key]
					predicted_move = key
		
	var index = moves.find(predicted_move)
	enemy_move = optimal_counters[index]
	
	# update transition scores and arrays AFTER deciding current move, so no cheating
	var decay_factor = 0.8
	
	# apply decay to markov
	for previous_move in transition_scores:
		for next_move in transition_scores[previous_move]:
			transition_scores[previous_move][next_move] *= decay_factor
	# apply decay to statistical
	for key in action_scores:
			action_scores[key] *= decay_factor
			
	if past_player_moves.size() > 0:
		var previous_move = past_player_moves[-1]
		# update markov
		transition_scores[previous_move][player_move] += 1
		# update statistical model
		action_scores[player_move] = 0.8*(action_scores[previous_move]) + 1
	
	past_comp_moves.append(enemy_move)
	past_player_moves.append(player_move) 
	
	# check who won
	move_checker(player_move, enemy_move)
	

func move_checker(player_move, enemy_move):
	
	#if player_move == enemy_move:
		#past_round_results.append("tie") #record that the round was tied
		#pass
	#if (player_move == "attack" and enemy_move == "magic") or (player_move == "parry" and enemy_move == "attack") or (player_move == "magic" and enemy_move == "parry"):
		#current_enemy_health = max(0, current_enemy_health - State.player_damage)
		##attackSound.play();
		#set_health($EnemyContatiner/EnemyHealthBar, current_enemy_health, State.enemy_max_health)
		#past_round_results.append("player") #record that player won
	#else:
		#current_player_health = max(0, current_player_health - State.enemy_damage)
		#set_health($PlayerContatiner/HBoxContainer/PlayerHealthBar, current_player_health, State.player_max_health)
		#past_round_results.append("computer") #record that computer won
	#
	
	#########  How each move interacts with each other ##############
	if player_move == "attack":
		if enemy_move == "attack": #both choose attack
			current_enemy_health = max(0, current_enemy_health - State.player_damage)
			set_health($EnemyContatiner/EnemyHealthBar, current_enemy_health, State.enemy_max_health)
			current_player_health = max(0, current_player_health - State.enemy_damage)
			set_health($PlayerContatiner/HBoxContainer/PlayerHealthBar, current_player_health, State.player_max_health)
			display_battle_text("Both of you slash at each other. You take " + str(State.enemy_damage) +" damage and deal " + str(State.player_damage) + " damage.")
			await(textbox_closed)
			past_round_results.append("tie")
			
		elif enemy_move == "parry": #player choose attack, enemy choose parry
			current_player_health = max(0, current_player_health - State.enemy_parry)
			set_health($PlayerContatiner/HBoxContainer/PlayerHealthBar, current_player_health, State.player_max_health)
			display_battle_text("Timmy parries your attack and hits you for " + str(State.enemy_parry) + " damage.")
			await(textbox_closed)
			past_round_results.append("computer")
			
		elif enemy_move == "magic": #player takes half magic damge, enemy takes half magic and full attack
			current_enemy_health = max(0, current_enemy_health - State.player_damage - floori(State.enemy_magic/2))
			set_health($EnemyContatiner/EnemyHealthBar, current_enemy_health, State.enemy_max_health)
			current_player_health = max(0, current_player_health - floori(State.enemy_magic/2))
			set_health($PlayerContatiner/HBoxContainer/PlayerHealthBar, current_player_health, State.player_max_health)
			display_battle_text("You slash at Timmy as he casts a spell. You take " + str(floori(State.enemy_magic/2)) + " damage, but Timmy takes " + str(State.player_damage + floori(State.enemy_magic/2)) + " damage.")
			await(textbox_closed)
			past_round_results.append("player")
	
	if player_move == "parry":
		if enemy_move == "attack":
			current_enemy_health = max(0, current_enemy_health - State.player_parry)
			set_health($EnemyContatiner/EnemyHealthBar, current_enemy_health, State.enemy_max_health)
			display_battle_text("You parry Timmy's slash and riposte dealing " + str(State.player_parry) + " damage.")
			await(textbox_closed)
			past_round_results.append("player")
			
		elif enemy_move == "parry":
			past_round_results.append("tie") #record that the round was tied
			display_battle_text("Both of you try to parry each and stand there baffled.")
			await(textbox_closed)
			pass
			
		elif enemy_move == "magic":
			current_player_health = max(0, current_player_health - State.enemy_magic)
			set_health($PlayerContatiner/HBoxContainer/PlayerHealthBar, current_player_health, State.player_max_health)
			display_battle_text("You try to parry Timmy's magic, but take the full force of it taking " + str(State.enemy_magic) + " damage")
			await(textbox_closed)
			past_round_results.append("computer")
			
	if player_move == "magic":
		if enemy_move == "attack":
			current_enemy_health = max(0, current_enemy_health - floori(State.player_magic/2))
			set_health($EnemyContatiner/EnemyHealthBar, current_enemy_health, State.enemy_max_health)
			current_player_health = max(0, current_player_health - State.enemy_damage - floori(State.player_magic/2))
			set_health($PlayerContatiner/HBoxContainer/PlayerHealthBar, current_player_health, State.player_max_health)
			display_battle_text("You try to use magic, but Timmy slashs you. You take " + str(State.enemy_damage + floori(State.player_magic/2) + " damage and Timmy takes " + str(floori(State.player_magic/2)) + " damage."))
			await(textbox_closed)
			past_round_results.append("computer")
		
		elif enemy_move == "parry":
			current_enemy_health = max(0, current_enemy_health - State.player_magic)
			set_health($EnemyContatiner/EnemyHealthBar, current_enemy_health, State.enemy_max_health)
			display_battle_text("You blast through Timmy's parry. Timmy takes " + str(State.player_magic) + " damage.")
			await(textbox_closed)
			past_round_results.append("player")
	
		elif enemy_move == "magic":
			current_enemy_health = max(0, current_enemy_health - floori(State.player_magic/2))
			set_health($EnemyContatiner/EnemyHealthBar, current_enemy_health, State.enemy_max_health)
			current_player_health = max(0, current_player_health - floori(State.enemy_magic/2))
			set_health($PlayerContatiner/HBoxContainer/PlayerHealthBar, current_player_health, State.player_max_health)
			display_battle_text("Both of you use magic causing your spells to clash midair. You take " + str(floori(State.player_magic/2)) + " damage and Timmy takes " + str(floori(State.enemy_magic/2)) + " damage.")
			await(textbox_closed)
			past_round_results.append("tie")
	
	###########  End of move interactions ##############
	
	if current_player_health == 0 or current_enemy_health == 0:
		if current_player_health == 0:
			display_battle_text("You Loss!")
			await(textbox_closed)
		elif current_enemy_health == 0:
			display_battle_text("You Won!")
			await(textbox_closed)
		elif current_player_health == 0 and current_enemy_health == 0:
			display_battle_text("You Tie!")
			await(textbox_closed)
		game_counter += 1
		if game_counter == 3: #end after three games
			get_tree().quit()
		else:
			_ready()
