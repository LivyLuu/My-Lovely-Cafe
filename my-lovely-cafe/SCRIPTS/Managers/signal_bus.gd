extends Node

var brewing_storage = false

func update_brewing(brewing):
	brewing_storage = brewing
	
signal coffee_ready_to_sell(item: MenuItem)
signal brewing_started() 
signal brewing_ended() 
signal customer_is_ordering(item: MenuItem)
signal cup_filled(glass: Node3D, item: MenuItem)
signal start_day()
signal end_day()
signal item_profit_being_totalled(item_profit: int) 
signal start_selling_water()
signal scoop_entered_coffee_zone()
signal sell_items_checkout()
signal start_desktop_mode()
signal collect_cash()
signal tutorial_hands()
signal tutorial_hands_disabled()
signal highlight_x_btn()
signal highlight_y_btn()

signal cash_collected()
signal customer_exiting()
signal menu_is_opened()
signal alley_menu_on()
signal in_game_menu_on()

func customer_starts_walking():
	pass
	
func customer_stops_walking():
	pass
