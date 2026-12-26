Config = {
  -- /photoprops essai : refait les 20 de l'essai. /photoprops : toute la liste (props.txt), et la reprend où elle en était.
  -- La même commande arrête une série en cours. /photoprops vides : retente les photos vides et les objets interrompus.
  -- /photoprops floues : refait celles de refaire.txt (tools/flou.py). /photoprops inconnus : retente les noms refusés par le jeu.
  -- /photoprops cadrage : reprend celles de cadrage.txt (tools/cadrage.py), en mesurant l'objet sur la photo pour le recentrer.
  command = 'photoprops',
  ace = 'senary.propshots',    -- droit demandé (server.cfg)

  rank = 'owner',              -- ou ce rang de ZEX : son groupe ACE se perd quand la connexion est refaite

  size = 384,                  -- pixels (ZexM : 512 au plus, mais 384 est le plus grand déjà utilisé par ZEX)
  delay = 700,                 -- ms d'attente avant la photo, le temps que les textures arrivent
  height = 60.0,               -- mètres au-dessus du joueur, au moins, pour n'avoir que du ciel derrière
  lookUp = 25.0,               -- la caméra regarde vers le haut…
  seenFrom = 18.0,             -- … et l'objet est penché pour être vu d'autant de degrés au-dessus
  seenFlat = 62.0,             -- un objet couché et plat (carte, assiette, tapis) est vu de bien plus haut
  flat = 0.15,                 -- plat : épaisseur sous cette part des deux autres dimensions
  fill = 0.86,                 -- part de l'image prise par l'objet
  fov = 35.0,
  near = 1.2,                  -- plus près, l'image est floue : on zoome à la place
  far = 14.0, maxFov = 45.0,   -- plus loin, on élargit d'abord la vue, mais pas au point de voir l'horizon
  wideFov = 75.0,              -- deuxième chance si un grand objet n'apparaît pas de loin
  light = 1.0,                 -- lumière d'appoint depuis la caméra, 0 pour l'enlever
  hour = 12, weather = 'am_clear',
  sure = 30.0, minGap = 4.0,   -- écart avec le ciel vide (0 à 255) : sûr au-dessus de sure, vide sous minGap, entre les deux on revérifie

  -- /photoprops reglages : chaque objet flou de tune avec chaque réglage, dans essai-reglages/. near : distance ; crop : part de
  -- l'écran gardée, avec une vue élargie d'autant (moins de zoom, même cadrage) ; delay : ms d'attente.
  settings = {
    { id = 'actuel' },
    { id = 'attente-3s', delay = 3000 },
    { id = 'pres-0m6', near = 0.6 },
    { id = 'loin-2m5', near = 2.5 },
    { id = 'loin-5m', near = 5.0 },
    { id = 'centre-50', crop = 0.5 },
    { id = 'centre-35', crop = 0.35 },
    { id = 'centre-50-pres', crop = 0.5, near = 0.6 },
    { id = 'centre-35-pres', crop = 0.35, near = 0.6 },
    { id = 'centre-50-loin', crop = 0.5, near = 2.5 },
    { id = 'actuel-bis' },         -- comme le premier, textures déjà chargées : dit si l'ordre compte
  },
  tune = {
    'prop_am_ld_earbud_micro_01a', 'prop_am_watchface_crowex_f_000_01a', 'prop_am_card_joh_monalisa_silver_01a', 'prop_am_soda_sprunk_can_01a_open',
    'prop_am_jelly_tub_01a', 'prop_am_orange_01a', 'prop_am_tool_nail_01a', 'prop_am_code_chainlink_01a',
    'prop_am_cell_phone_01a', 'prop_am_spreads_jam_01a', 'prop_am_tool_ratchet_01a', 'prop_am_cs_photo_jl_01a',
  },

  trial = {
    'prop_am_card_rtfce_krueks_blue_01a', 'prop_am_card_mana_stills_reg_01a', 'prop_am_com_cash_pile_pocket_02a', 'prop_am_plate_01a',
    'prop_am_knife_chef_01a', 'prop_am_magazine_hunting_01a', 'prop_am_toiletroll_01a', 'prop_am_tennis_racket_01a',
    'prop_am_guitar_acoustic_01a', 'prop_am_chair_metal_11a', 'prop_am_door_res_08a_r', 'prop_am_fence_chainlink_04b',
    'prop_am_mattress_queen_megarig_01a', 'prop_am_parasol_beach_04c', 'prop_am_boat_row_05a', 'prop_am_wreck_boat_02a',
    'prop_am_lift_scissor_01a', 'prop_am_streetlight_18a', 'veg_tree_button_mangrove_sml_01', 'veg_tree_palm_coconut_med_05',
  },
}
