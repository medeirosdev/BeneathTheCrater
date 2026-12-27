extends Node3D
## Exploração: um andar gerado por seed, renderizado uma sala por vez.
##
## Combate de postura: lento, pesado e punitivo. Cada inimigo pode matar.
##   Clique esquerdo golpe (segurar = golpe forte) · Clique direito guarda
##   (apertar no instante do golpe inimigo = APARAR) · Shift rola (esquiva)
##   Espaço pula · C agacha (furtividade) · R frasco · F arremessa a bolsa
##   E interage · Tab bolsa · Esc pausa
## Golpe fatal: em quem está com a postura quebrada ou distraído (pelas costas).
## A bolsa é a arma: itens guardados nela dão elemento ao golpe (ver Bolsa).
## Captura: ... exploracao.tscn -- --captura=x.png [--seed=N] [--sala=ID] [--tempo=2.5]

const VELOCIDADE := 3.3
const VEL_AGACHADO := 1.9
const VEL_GUARDA := 2.0
const ACELERACAO := 32.0
const FREIO := 26.0
## Fração da velocidade que sobra golpeando (antes/depois do impacto).
const MOB_PREPARO := 0.5
const MOB_RECUPERA := 0.3
## Distância extra em que a mira procura um alvo para avançar até ele.
const RAIO_MIRA := 3.2
const DURACAO_ROLAR := 0.36
## Giro máximo do explorador (rad/s): andando livre e preparando um golpe.
const GIRO_LIVRE := 20.0
const GIRO_PREPARO := 10.0
const VIDA_MAX := 10
const FRASCOS_BASE := 3
const CURA_FRASCO := 5
## Janela para aparar (s) depois de apertar a guarda; menor se apertar sem parar.
const JANELA_APARAR := 0.2
const JANELA_APARAR_SPAM := 0.08
const YAW_CAMERA := deg_to_rad(45.0)
const PITCH_CAMERA := deg_to_rad(-42.0)
const E := RigVoxel.Estado
## Centro da bolsa em relação ao pivô dela (alça no ombro).
const CENTRO_BOLSA := Vector3(0, -0.25, -0.3)
## Golpes do combo (clique esquerdo): impacto e fim em segundos.
const COMBO := [
	{"estado": RigVoxel.Estado.GOLPE_LADO, "impacto": 0.24, "fim": 0.5, "area": false, "alcance": 2.1, "mult": 1.0},
	{"estado": RigVoxel.Estado.GOLPE_REVES, "impacto": 0.24, "fim": 0.5, "area": false, "alcance": 2.1, "mult": 1.0},
	{"estado": RigVoxel.Estado.GIRO, "impacto": 0.36, "fim": 0.8, "area": true, "alcance": 2.3, "mult": 1.5},
]
## Cada arma tem seu próprio combo (passos): alcance, cone, ritmo e força
## mudam a cada golpe. alcance em m; arco = cone (dot mínimo: menor = mais
## largo); area = pancada em círculo; avanco = quanto o golpe te leva junto;
## o último passo é o "finalizador" (mais forte e mais lento).
const GOLPES_ARMA := {
	# ADAGA: curtíssima e rápida, 4 golpes, finaliza com estocada
	"adaga": {"impacto": 0.14, "fim": 0.32, "alcance": 1.35, "arco": 0.3, "mult": 0.8, "postura": 0.6, "passos": [
		{"anim": RigVoxel.Estado.CORTE}, {"anim": RigVoxel.Estado.VARRER, "arco": 0.0}, {"anim": RigVoxel.Estado.CORTE},
		{"anim": RigVoxel.Estado.ESTOCADA, "alcance": 1.7, "arco": 0.6, "mult": 1.3, "postura": 1.1, "impacto": 0.18, "fim": 0.5, "avanco": 5.0}]},
	# ESPADA: equilibrada; corte, varrida larga, estocada que alcança longe
	"espada": {"impacto": 0.22, "fim": 0.48, "alcance": 1.9, "arco": 0.1, "mult": 1.0, "postura": 1.0, "passos": [
		{"anim": RigVoxel.Estado.CORTE}, {"anim": RigVoxel.Estado.VARRER, "alcance": 1.8, "arco": -0.35, "mult": 0.9},
		{"anim": RigVoxel.Estado.ESTOCADA, "alcance": 2.5, "arco": 0.75, "mult": 1.45, "postura": 1.5, "impacto": 0.26, "fim": 0.62, "avanco": 4.5}]},
	# CIMITARRA: varridas largas em sequência, sem estocada
	"cimitarra": {"impacto": 0.2, "fim": 0.44, "alcance": 2.0, "arco": -0.3, "mult": 0.9, "postura": 0.85, "passos": [
		{"anim": RigVoxel.Estado.VARRER}, {"anim": RigVoxel.Estado.VARRER, "arco": -0.45}, {"anim": RigVoxel.Estado.CORTE, "arco": 0.1, "mult": 1.0},
		{"anim": RigVoxel.Estado.VARRER, "alcance": 2.2, "arco": -0.6, "mult": 1.3, "impacto": 0.24, "fim": 0.6}]},
	# MACHADO: lento e largo; varrida e depois um golpe por cima que racha postura
	"machado": {"impacto": 0.34, "fim": 0.82, "alcance": 1.95, "arco": -0.4, "mult": 1.3, "postura": 1.4, "pesado": true, "passos": [
		{"anim": RigVoxel.Estado.VARRER}, {"anim": RigVoxel.Estado.CORTE, "alcance": 2.05, "arco": 0.35, "mult": 1.75, "postura": 2.2, "impacto": 0.42, "fim": 0.98, "avanco": 3.5}]},
	"picareta": {"impacto": 0.34, "fim": 0.8, "alcance": 1.8, "arco": 0.3, "mult": 1.2, "postura": 1.7, "pesado": true, "passos": [
		{"anim": RigVoxel.Estado.CORTE}, {"anim": RigVoxel.Estado.CORTE, "mult": 1.5, "postura": 2.3, "impacto": 0.4, "fim": 0.95}]},
	"martelo": {"impacto": 0.45, "fim": 1.0, "alcance": 1.8, "area": 1.25, "mult": 1.6, "postura": 2.0, "pesado": true, "passos": [
		{"anim": RigVoxel.Estado.PANCADA}, {"anim": RigVoxel.Estado.PANCADA, "area": 1.5, "mult": 1.9, "postura": 2.6, "impacto": 0.5, "fim": 1.1}]},
	"maca": {"impacto": 0.4, "fim": 0.85, "alcance": 1.7, "area": 1.0, "mult": 1.3, "postura": 1.6, "pesado": true, "passos": [
		{"anim": RigVoxel.Estado.CORTE}, {"anim": RigVoxel.Estado.PANCADA, "area": 1.2, "mult": 1.6, "postura": 2.1, "impacto": 0.46, "fim": 1.0}]},
	# LANÇA: a mais longa e estreita; duas estocadas e uma varrida para afastar
	"lanca": {"impacto": 0.27, "fim": 0.52, "alcance": 2.9, "arco": 0.82, "mult": 1.0, "postura": 0.9, "passos": [
		{"anim": RigVoxel.Estado.ESTOCADA}, {"anim": RigVoxel.Estado.ESTOCADA, "alcance": 3.1, "mult": 1.1, "avanco": 3.5},
		{"anim": RigVoxel.Estado.VARRER, "alcance": 2.5, "arco": -0.25, "mult": 0.8, "postura": 1.4, "impacto": 0.32, "fim": 0.7}]},
	"tridente": {"impacto": 0.24, "fim": 0.5, "alcance": 3.0, "arco": 0.75, "mult": 0.85, "postura": 0.9, "passos": [
		{"anim": RigVoxel.Estado.ESTOCADA}, {"anim": RigVoxel.Estado.ESTOCADA}, {"anim": RigVoxel.Estado.ESTOCADA, "alcance": 3.3, "arco": 0.65, "mult": 1.4, "postura": 1.5, "impacto": 0.3, "fim": 0.72, "avanco": 5.0}]},
	# FOICE: varrida enorme mas fraca de perto (gira em volta)
	"foice": {"impacto": 0.34, "fim": 0.66, "alcance": 2.3, "arco": -0.5, "mult": 1.05, "postura": 1.0, "passos": [
		{"anim": RigVoxel.Estado.VARRER}, {"anim": RigVoxel.Estado.VARRER, "alcance": 2.5, "arco": -0.75, "mult": 1.3, "impacto": 0.38, "fim": 0.8}]},
	"garras": {"impacto": 0.11, "fim": 0.28, "alcance": 1.3, "arco": 0.25, "mult": 0.55, "postura": 0.45, "passos": [
		{"anim": RigVoxel.Estado.CORTE}, {"anim": RigVoxel.Estado.ESTOCADA}, {"anim": RigVoxel.Estado.CORTE}, {"anim": RigVoxel.Estado.VARRER, "arco": -0.2},
		{"anim": RigVoxel.Estado.ESTOCADA, "alcance": 1.6, "mult": 1.1, "postura": 0.9, "impacto": 0.16, "fim": 0.45, "avanco": 5.5}]},
	"cajado": {"anims": [RigVoxel.Estado.ESTOCADA], "impacto": 0.3, "fim": 0.6, "tiro": "magia", "vel": 9.0, "mult": 1.1, "postura": 0.8},
	"arco": {"anims": [RigVoxel.Estado.DISPARO], "impacto": 0.2, "fim": 0.42, "tiro": "flecha", "vel": 17.0, "mult": 1.0, "postura": 0.6},
	"besta": {"anims": [RigVoxel.Estado.DISPARO], "impacto": 0.25, "fim": 1.1, "tiro": "virote", "vel": 22.0, "mult": 2.2, "postura": 1.4},
	# duas mãos: lentas, largas, pesadas; travam o frasco no meio do combo
	"montante": {"impacto": 0.5, "fim": 1.15, "alcance": 2.5, "arco": -0.35, "mult": 1.9, "postura": 2.3, "pesado": true, "duas_maos": true, "passos": [
		{"anim": RigVoxel.Estado.VARRER}, {"anim": RigVoxel.Estado.CORTE, "arco": 0.2, "mult": 2.1},
		{"anim": RigVoxel.Estado.PANCADA, "alcance": 2.2, "area": 1.4, "mult": 2.5, "postura": 3.0, "impacto": 0.6, "fim": 1.35}]},
	"mangual": {"impacto": 0.42, "fim": 0.92, "alcance": 2.0, "area": 1.8, "giro": true, "mult": 1.4, "postura": 1.6, "pesado": true, "passos": [
		{"anim": RigVoxel.Estado.VARRER}, {"anim": RigVoxel.Estado.PANCADA, "area": 2.1, "mult": 1.7, "impacto": 0.5, "fim": 1.05}]},
	"marreta": {"anims": [RigVoxel.Estado.PANCADA], "impacto": 0.66, "fim": 1.4, "alcance": 2.0, "area": 1.6, "mult": 2.4, "postura": 3.0, "pesado": true, "duas_maos": true},
}
## Momento natural do impacto de cada animação (s), para ajustar a velocidade.
const IMPACTO_ANIM := {
	RigVoxel.Estado.CORTE: 0.22, RigVoxel.Estado.VARRER: 0.36, RigVoxel.Estado.ESTOCADA: 0.27,
	RigVoxel.Estado.PANCADA: 0.45, RigVoxel.Estado.DISPARO: 0.2,
}
const TEMPO_SEGURAR := 0.25
## Fôlego: golpear, rolar e puxar o arco gastam; sem fôlego não dá para atacar.
const FOLEGO_MAX := 100.0
const FOLEGO_REGEN := 34.0
const FOLEGO_ESPERA := 0.7
const CUSTO_GOLPE := 15.0
const CUSTO_PESADO := 24.0
const CUSTO_FORTE := 28.0
const CUSTO_ROLAR := 20.0
const CUSTO_PUXAR := 8.0
const DRENO_ARCO := 14.0
## Arco: tempo para puxar a corda até o fim (dividido pela velocidade de ataque).
const TEMPO_PUXAR := 0.95
const GRAVIDADE := 18.0

var andar: Dictionary
var sala: Sala
var jogador: RigVoxel
var vida := VIDA_MAX
var moedas := 0
var bolsa := Bolsa.new()
var ia: IAInimigos
var armadilhas: Armadilhas
var ideias: Ideias
var _voto_cd := 0.0
var _hud_ajuda: Label
var _ajuda_t := 25.0
var _env: Environment
var _efeitos: EfeitosTela
var _sonda: ReflectionProbe
var _efeitos_aquecidos := false
## Almas do Abismo: caem dos inimigos e despertam nós da árvore passiva.
var almas := 0
var explorador_n := 1
var arvore: Dictionary
## Nós despertos da árvore (id -> true). O 0 (centro) já vem desperto.
var alocados: Dictionary = {}
var _arvore_ui: ArvoreUI
var _hud_almas: Label
## Lutando com a arma da mão (verdadeiro) ou com a bolsa (falso). Q troca.
var arma_ativa := true
## Flechas e magias do jogador em voo.
var _tiros: Array[Dictionary] = []
## Efeitos dos consumíveis: nome -> segundos que faltam.
var _buffs: Dictionary = {}
## --perf=1: mede quadros (pior, médio) e conta nós/luzes a cada 3 s.
var _perf := false
var _perf_t := 0.0
var _perf_n := 0
var _perf_pior := 0.0
var _perf_soma := 0.0
var _perf_script := 0
var _bandagem_acum := 0.0
var _luz_sinal: OmniLight3D
## Isca no chão: posição e tempo (os bichos correm até ela).
var isca_pos := Vector3.INF
var isca_t := 0.0
## Rastro dos golpes (fita de luz que segue a ponta da arma).
var _rastro: MeshInstance3D
var _rastro_pts: Array = []
var _malha_arma: MeshInstance3D
var _malha_escudo: MeshInstance3D
var _escudo_no_braco := false
## Pose do escudo pendurado no braço (antes de erguer a guarda).
const ESCUDO_REPOUSO := Vector3(0.13, -0.6, 0.05)
var _hud_arma_icone: TextureRect

# combate de postura (lidos pelo HUD e pela IA)
var postura := 0.0
var cambaleio := 0.0
var frascos := FRASCOS_BASE
var vinheta := 0.0
var agachado := false
## Raio em que os inimigos ouvem o explorador (andar, golpear, rolar).
var ruido := 0.0
## Muda a cada golpe do jogador (a IA reage erguendo a guarda).
var ataque_id := 0

var _seed := 0
var _numero := 1
var _camera: Camera3D
var _dist_camera := 12.0
## Zoom da rodinha do mouse (multiplica a distância da câmera).
var _zoom := 1.0
var _zoom_alvo := 1.0
var _tremor := 0.0
var _transicao := false
var _morto := false
var _tempo_na_sala := 0.0

var _hud: HudCombate
var _hud_andar: Label
var _hud_titulo: Label
var _hud_desc: Label
var _hud_aviso: Label
var _hud_dica: Label
var _hud_morte: Label
var _minimapa: Minimapa
var _fade: ColorRect
var _hud_slots: HBoxContainer
var _hud_golpe: Label
var _hud_moedas: Label
var _hud_item: Label
var _painel: PainelItens
var _retrato_inv: RetratoInventario
## Sentado numa fogueira (menu de gemas aberto).
var _sentado := false
var _fogueira_atual := Vector3.INF
var _cura_fogueira_t := 0.0
var _loja_aberta := false
var _interacao := Callable()
## Onde está a coisa da interação atual (clique do mouse em cima dela = [E]).
var _interacao_pos := Vector3.INF
var _mouse_mao := false
var _luz_bolsa: OmniLight3D
var _fx_bolsa: Dictionary = {}
var _brilho_golpe := 0.0
var _cartao: PanelContainer
var _cartao_texto: RichTextLabel
var _cartao_icone: TextureRect
var _inv_aberto := false
## Nós visuais do equipamento no explorador (armas saindo da bolsa etc.).
var _visuais_equip: Array[Node3D] = []
var _pausa: MenuPausa
var narrador: Narrador
var _hud_narrador: Label
var _dicas_vistas: Dictionary = {}
# ações do explorador
var _combo := 0
var _fim_ultimo_golpe := -10.0
var _clique_t := -1.0
var _carregando := false
var _carga_cheia := false
var folego := FOLEGO_MAX
## Marcado pelo feixe do drone: recebe 50% a mais de dano até esse instante.
var _marcado_ate := -1.0
## Dinâmicas do bioma (Sala.zonas).
var _na_agua := false
var _alarme_cd := 0.0
var _goteira_cd := 4.0
var _folego_espera := 0.0
## > 0 = acabou de tentar agir sem fôlego (a barra pisca)
var folego_falta_t := 0.0
var puxando := false
## 0..1: quanto a corda está puxada
var puxada := 0.0
## segundos segurando a corda no máximo (cansa e treme)
var _segurando_max := 0.0
var _som_tensao_t := 0.0
## desvio atual da mira (rad): balança no começo da puxada e com a fadiga
var desvio_mira := 0.0
var fadiga_arco := 0.0
var _linha_mira: MeshInstance3D
var _lenta_ate := 0
var _hitstop_ate := 0
## Porta recomendada nesta sala ("" = nenhuma) e a sala para onde ela leva.
var rota_dir := ""
var rota_destino := -1
var _marcas_porta: Array = []
## Tempo restante preso numa ação (golpe, gole, tropeço...).
var _acao_t := 0.0
var _impacto_em := -10.0
## Ação apertada durante outra; executa assim que puder.
var _buffer := ""
var _buffer_t := 0.0
var _vel := Vector3.ZERO
## Avanço do golpe (decai rápido) e se o golpe atual pode ser encadeado.
var _impulso := Vector3.ZERO
var _folga_camera := Vector3.ZERO
var _encadear_ok := false
var _passo_t := 0.0
var _lento_gelo := 0.0
var _bebendo := false
var _rolando := 0.0
var _rolar_dir := Vector3.ZERO
var _recarga_rolar := 0.0
var _guardando := false
var _aparar_t := -10.0
var _janela := JANELA_APARAR
var _ultimo_aperto_guarda := -10.0
var _t_postura := 0.0
var _altura := 0.0
var _vel_y := 0.0
var _mergulho := 0  # 0 nada, 1 parado no ar, 2 descendo
var _t_mergulho := 0.0
var _invulneravel := 0.0
var _bonus_elem := 0
## Bolsa arremessada: nó no chão (ou voando) e posição.
var _bolsa_fora: Node3D
var _bolsa_voando := false

var _captura := ""
var _tempo_captura := 2.5
var _sala_inicial := -1
var _tempo := 0.0
## Segundos no andar atual (o Corrompido só vem depois de um tempo).
var _tempo_andar := 0.0
## Sacrifícios e presentes deste explorador (voltam ao normal quando ele morre).
var _vida_sacrificada := 0
var _frascos_extra := 0
var _maldito := false
## Escuridão, nevasca, gelo fino.
var _lanterna: OmniLight3D
var _contorno: OmniLight3D
var _farol: SpotLight3D
var _lua: DirectionalLight3D
var _passo_fase := 0
var _forcar_escuro := false
var _pe_esquerdo := false
var _neve: CPUParticles3D
var _nevasca_fx: CPUParticles3D
var nevasca := false
var eventos: EventosAndar
## Co-op em rede local (null no jogo solo).
var coop: Coop
var _descida_autorizada := false
var _clima_t := 120.0
var _caindo := false
var _ultima_causa := "o frio"
var _hud_epitafio: Label
var _mapa: MapaAndar
## Exploradores mortos nesta expedição: {n, arma, passivas} (viram Corrompidos).
var _caidos: Array[Dictionary] = []
## Como você luta (contagem da expedição): lida pelo Corrompido e pelo narrador.
var estilo := {"ataque": 0, "aparo": 0, "rola": 0, "frasco": 0, "longe": 0, "fatal": 0}
var _estilo_ultimo := {"ataque": -1, "aparo": -10.0, "rola": false, "frasco": false}
## Modo automático: um "bot" explora, luta e atravessa portas (teste e demonstração).
var _auto := false
## Teste: começa com um kit de itens sorteados (--kit=semente).
var _kit := 0
var _retrato := ""
## Teste: dispara uma ação logo no começo (--acao=giro, carga, guarda, inventario...).
var _acao_teste := ""
var _acao_feita := false
var _alvo_porta := ""
var _caminho := PackedVector3Array()
var _recalc_caminho := 0.0

func _ready() -> void:
	_ler_argumentos()
	if _seed == 0 and EstiloUI.seed_escolhida != 0:
		_seed = EstiloUI.seed_escolhida
		EstiloUI.seed_escolhida = 0
	if _seed == 0:
		randomize()
		_seed = randi() % 1000000
	armadilhas = Armadilhas.new(self)
	add_child(armadilhas)
	ia = IAInimigos.new(self)
	add_child(ia)
	_criar_ambiente()
	_criar_hud()
	Som.musica(true)
	_pausa = MenuPausa.new()
	add_child(_pausa)
	_pausa.nova_expedicao.connect(_nova_seed)
	narrador = Narrador.new()
	add_child(narrador)
	narrador.andar_narrado.connect(_ao_narrar_andar)
	narrador.sala_narrada.connect(_ao_narrar_sala)
	narrador.estado_mudou.connect(func(ativo: bool):
		_hud_narrador.text = "✦ narrador local · %s" % Narrador.MODELO if ativo else "")
	jogador = ModelosVoxel.rig("explorador")
	add_child(jogador)
	var lanterna := OmniLight3D.new()
	lanterna.light_color = Color("#ffb347")
	lanterna.light_energy = 1.0
	lanterna.omni_range = 3.5
	lanterna.position = Vector3(0.45, 0.4, 0.2)
	lanterna.name = "Lanterna"
	jogador.add_child(lanterna)
	_criar_marcador()
	_luz_bolsa = OmniLight3D.new()
	_luz_bolsa.omni_range = 2.8
	_luz_bolsa.light_energy = 0.0
	_luz_bolsa.position = CENTRO_BOLSA
	jogador.no_parte("bolsa").add_child(_luz_bolsa)
	if _kit != 0:
		var rng := RandomNumberGenerator.new()
		rng.seed = _kit
		bolsa.equipar(Itens.gerar(rng, 6, 3, "mochila"))
		bolsa.equipar(Itens.gerar(rng, 6, 3, "capacete_minerador"))
		bolsa.equipar(Itens.gerar(rng, 6, 3, "medalhao"))
		for base in ["espada", "machado", "lanca", "brasa_viva", "cristal_gelo"]:
			bolsa.adicionar(Itens.gerar(rng, 6, 2, base))
	_nova_arvore()
	_arvore_ui = ArvoreUI.new(self)
	add_child(_arvore_ui)
	_mapa = MapaAndar.new(self)
	add_child(_mapa)
	_atualizar_bolsa()
	_camera = Camera3D.new()
	_camera.fov = 35.0
	_camera.far = 120.0
	add_child(_camera)
	_efeitos = EfeitosTela.criar(self, _env, _camera)
	ideias = Ideias.new()
	ideias.m = self
	add_child(ideias)
	if Rede.ativo and Rede.em_rede():
		coop = Coop.new(self)
		add_child(coop)
	_novo_andar()


## Anel no chão sob o explorador com uma seta para onde ele mira: deixa claro
## quem é você e para onde vai o golpe.
func _criar_marcador() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.6, 0.75, 0.25, 0.6)
	mat.no_depth_test = true
	mat.render_priority = 1
	var anel := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.5
	tor.outer_radius = 0.56
	tor.rings = 40
	tor.ring_segments = 4
	tor.material = mat
	anel.mesh = tor
	anel.scale = Vector3(1, 0.04, 1)
	anel.position = Vector3(0, -0.12, 0)
	anel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	jogador.add_child(anel)
	var seta := MeshInstance3D.new()
	var prisma := PrismMesh.new()
	prisma.size = Vector3(0.26, 0.22, 0.02)
	prisma.material = mat
	seta.mesh = prisma
	seta.rotation = Vector3(-PI * 0.5, 0, 0)
	seta.position = Vector3(0, -0.12, 0.72)
	seta.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	jogador.add_child(seta)
	_lanterna = OmniLight3D.new()
	_lanterna.light_color = Color("#ffc890")
	_lanterna.light_energy = 0.0
	_lanterna.omni_range = 4.5
	_lanterna.shadow_enabled = true
	# sombra em duas semiesferas: 2 passadas por quadro em vez de 6
	_lanterna.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID
	_lanterna.visible = false
	_lanterna.position = Vector3(0, 1.6, 0.3)
	jogador.add_child(_lanterna)
	# luz de contorno: o explorador nunca some no cenário
	_contorno = OmniLight3D.new()
	_contorno.light_color = Color("#ffd2a0")
	_contorno.light_energy = 0.9
	_contorno.omni_range = 3.2
	_contorno.position = Vector3(0, 2.4, 0.9)
	jogador.add_child(_contorno)
	# farol do capacete: nas salas escuras é a única luz que você tem
	_farol = SpotLight3D.new()
	_farol.light_color = Color("#fff0d0")
	_farol.spot_angle = 30.0
	_farol.spot_angle_attenuation = 0.6
	_farol.spot_attenuation = 0.9
	_farol.shadow_enabled = true
	_farol.light_volumetric_fog_energy = 2.5
	_farol.visible = false
	var cabeca := jogador.no_parte("cabeca")
	if cabeca:
		cabeca.add_child(_farol)
		_farol.position = Vector3(0, 0.25, 0.45)
	else:
		jogador.add_child(_farol)
		_farol.position = Vector3(0, 1.7, 0.4)
	# o rig olha para +Z; a luz aponta para -Z: gira e inclina para o chão
	_farol.rotation = Vector3(deg_to_rad(-17), PI, 0)


# --- Andar e salas ------------------------------------------------------------

func _novo_andar() -> void:
	andar = GeradorAndar.gerar(_seed, _numero)
	ideias.preparar_andar(andar, _seed, _numero)
	ideias.registrar_desafio(_numero, explorador_n)
	PreAquecer.iniciar(andar)
	_tempo_andar = 0.0
	_efeitos_aquecidos = false
	_aplicar_bioma()
	_atualizar_hud_andar()
	narrador.narrar_andar(andar)
	if not _captura.is_empty():
		for s in andar["salas"]:
			print("sala %d: %s %dx%d portas=%s inimigos=%s extras=%s" % [s["id"], s["tipo"], s["largura"], s["profundidade"], s["portas"], s["inimigos"],
				{"secretas": s.get("secretas", {}), "evento": s.get("evento", ""), "escuro": s.get("escuro", false), "gelo": s.get("gelo_fino", 0), "elevador": s.get("elevador", false), "ideia": s.get("ideia", "")}])
	var inicio: int = _sala_inicial if _sala_inicial >= 0 else andar["inicio"]
	if _caindo:
		_caindo = false
		var opcoes: Array = andar["salas"].filter(func(x): return x["tipo"] in GeradorAndar.COMUNS)
		if not opcoes.is_empty():
			inicio = opcoes[randi() % opcoes.size()]["id"]
	_entrar_sala(inicio, "")


## Luz, névoa e fundo do bioma do andar.
func _aplicar_bioma() -> void:
	var b := Biomas.por_id(andar.get("bioma", "gelo"))
	if _env:
		_env.ambient_light_color = b["ambiente"]
		_env.volumetric_fog_albedo = b["nevoa"]
		_env.background_color = b["fundo"]
	if _numero > 1:
		get_tree().create_timer(0.9).timeout.connect(func():
			_mostrar_titulo("Andar %d · %s" % [_numero, b["nome"]], b["sub"]))


func _entrar_sala(id: int, porta: String) -> void:
	if _loja_aberta:
		_fechar_loja()
	_recolher_bolsa()
	ia.limpar()
	for t in _tiros:
		if is_instance_valid(t["no"]):
			(t["no"] as Node).queue_free()
	_tiros.clear()
	_carregando = false
	jogador.carga = 0.0
	_clique_t = -1.0
	_altura = 0.0
	_vel_y = 0.0
	_mergulho = 0
	_vel = Vector3.ZERO
	jogador.no_ar = false
	if sala != null:
		for e in sala.inimigos:
			if e.get("invasor", false):
				andar["invasor"]["hp"] = e["hp"]
		remove_child(sala)
		sala.queue_free()
	var def: Dictionary = andar["salas"][id]
	def["visitada"] = true
	if _forcar_escuro and def["tipo"] in GeradorAndar.COMUNS:
		def["escuro"] = true
	sala = Sala.new()
	add_child(sala)
	var t_montar := Time.get_ticks_usec()
	sala.montar(def)
	if _perf:
		print("[perf] montar sala %d (%s): %.1f ms" % [id, def["tipo"], (Time.get_ticks_usec() - t_montar) / 1000.0])
	aplicar_graficos()
	if coop:
		coop.sala_montada()
	armadilhas.preparar(sala)
	_aplicar_escuridao()
	_tempo_na_sala = 0.0
	if not _efeitos_aquecidos:
		_efeitos_aquecidos = true
		_aquecer_efeitos.call_deferred()
	var pos: Vector3
	if porta == "":
		pos = sala.ponto_livre()
	else:
		pos = sala.pos_entrada(porta)
	if coop:
		# cada explorador chega um passo ao lado do outro
		var lado := Vector3(-pos.z, 0, pos.x).normalized() if pos.length() > 0.1 else Vector3.RIGHT
		var desvio := lado * 0.8 * float(coop.indice_local() - 0.5 * (Rede.jogadores.size() - 1))
		if sala.pode_andar(pos + desvio, 0.35):
			pos += desvio
	jogador.position = pos + Vector3(0, 0.2, 0)
	jogador.rotation.y = atan2(-pos.x, -pos.z) if porta != "" else PI * 0.25
	_posicionar_camera(1.0)
	_sinalizar_portas()
	_minimapa.atualizar(andar, id)
	_mostrar_titulo(def["titulo"], def["descricao"])
	Som.centro_goteiras = Vector3.ZERO
	Som.raio_goteiras = maxf(sala.w, sala.d) * 1.6
	if coop == null or coop.host():
		_talvez_invadir(porta)
		_patrulha_na_sala()
	if sala.escuro:
		_dica("escuro", "Breu total: só o farol do capacete ilumina para onde você olha. Olhos acesos no escuro = algo te viu.")
	ideias.ao_entrar_sala()
	if not sala.inimigos.is_empty():
		_dica("furtivo", "Inimigos ainda não te viram: [C] agacha. Chegue pelas costas e golpeie para um golpe fatal.")


# --- Rota e sinais das portas -------------------------------------------------------

## Salas que o jogador conhece: as visitadas e as vizinhas delas.
func _salas_conhecidas() -> Dictionary:
	var c := {}
	for s2: Dictionary in andar["salas"]:
		if s2["visitada"]:
			c[s2["id"]] = true
			for d: String in s2["portas"]:
				if s2["portas"][d] != -1 and not _porta_fechada(s2, d):
					c[s2["portas"][d]] = true
	return c


func _porta_fechada(s2: Dictionary, d: String) -> bool:
	return s2.get("secretas", {}).get(d, false) and not s2.get("secretas_abertas", {}).get(d, false)


## Para onde ir: o selo (escada) se já foi visto; senão a sala inexplorada
## mais perto. Busca em largura pelas portas abertas das salas conhecidas.
func _calcular_rota() -> void:
	rota_dir = ""
	rota_destino = -1
	var salas: Array = andar["salas"]
	var atual: int = sala.def["id"]
	var conhecidas := _salas_conhecidas()
	var primeiro := {atual: ""}
	var pai := {}
	var dist := {atual: 0}
	var fila: Array = [atual]
	var alvo := -1
	var alvo_escada := -1
	while not fila.is_empty():
		var id: int = fila.pop_front()
		var s2: Dictionary = salas[id]
		if id != atual:
			if s2["tipo"] == "escada" and alvo_escada == -1 and (s2["visitada"] or _minimapa.revelar):
				alvo_escada = id
			if not s2["visitada"] and alvo == -1:
				alvo = id
			if not s2["visitada"]:
				continue  # não sabemos o que tem depois dela
		for d: String in ["n", "l", "s", "o"]:
			var viz: int = s2["portas"][d]
			if viz == -1 or _porta_fechada(s2, d) or not conhecidas.has(viz) or dist.has(viz):
				continue
			dist[viz] = dist[id] + 1
			pai[viz] = id
			primeiro[viz] = d if id == atual else primeiro[id]
			fila.append(viz)
	if alvo_escada != -1:
		alvo = alvo_escada
	var caminho: Array = []
	if alvo != -1:
		rota_destino = alvo
		rota_dir = primeiro[alvo]
		var k := alvo
		while k != atual:
			caminho.append(k)
			k = pai[k]
		caminho.append(atual)
	_minimapa.rota_destino = rota_destino
	_minimapa.rota_salas = caminho


## Cada porta ganha luz/névoa conforme o que tem do outro lado (sem texto).
func _sinalizar_portas() -> void:
	for mk in _marcas_porta:
		if is_instance_valid(mk):
			(mk as Node).queue_free()
	_marcas_porta.clear()
	_calcular_rota()
	var salas: Array = andar["salas"]
	for d: String in Sala.DIRS:
		if not sala.tem_porta(d):
			continue
		var viz: Dictionary = salas[sala.def["portas"][d]]
		var estado := ""
		if d == rota_dir:
			estado = "rota"
		elif not viz["visitada"]:
			estado = "inexplorada"
		elif viz["tipo"] == "escada":
			estado = "selo"
		elif viz["tipo"] == "acampamento":
			estado = "fogueira"
		_marcas_porta.append(MarcaPorta.criar(sala, d, estado if estado != "" else "visitada"))


func _atualizar_hud_andar() -> void:
	var nome: String = andar.get("nome", "")
	_hud_andar.text = ("ANDAR %d  ·  %s" % [_numero, nome.to_upper()]) if nome != "" else ("ANDAR %d" % _numero)


# --- O Corrompido (invasor) -----------------------------------------------------------

## Uma vez por andar, um explorador corrompido invade; depois que aparece,
## ele te segue de sala em sala até um dos dois morrer.
func _talvez_invadir(porta: String) -> void:
	if not andar.has("invasor"):
		andar["invasor"] = {"estado": "nenhum", "visitadas": 0}
	var inv: Dictionary = andar["invasor"]
	var tipo: String = sala.def["tipo"]
	if tipo in ["entrada", "acampamento"]:
		return
	var sala_agora := sala
	match inv["estado"]:
		"cacando":
			get_tree().create_timer(3.0).timeout.connect(func():
				if sala == sala_agora and not _morto and inv["estado"] == "cacando":
					_invadir(porta, false))
		"nenhum":
			inv["visitadas"] += 1
			var teste := _acao_teste == "corrompido"
			# nunca no 1º andar; depois, só após 5 salas e 2,5 min no andar
			if not teste and (_numero < 2 or inv["visitadas"] < 5 or _tempo_andar < 150.0):
				return
			var rng := RandomNumberGenerator.new()
			rng.seed = hash([_seed, _numero, sala.def["id"], "invasor"])
			if teste or rng.randf() < 0.18 + 0.1 * (inv["visitadas"] - 5):
				inv["estado"] = "cacando"
				get_tree().create_timer(1.5 if _acao_teste == "corrompido" else 5.0).timeout.connect(func():
					if sala == sala_agora and not _morto:
						_invadir(porta, true))


# --- Mundo: segredos, eventos, escuridão, gelo, clima, elevador, patrulhas -----------

func _checar_secretas(centro: Vector3, alcance: float) -> void:
	for ps in sala.paredes_secretas.duplicate():
		var dir: String = ps["dir"]
		var p := sala.pos_porta(dir)
		if Vector2(centro.x - p.x, centro.z - p.z).length() < alcance + 1.0:
			_quebrar_secreta(dir)


func _quebrar_secreta(dir: String, remoto := false) -> void:
	if coop and not remoto:
		coop.enviar_secreta(dir)
	sala.abrir_secreta(dir)
	var outro: int = sala.def["portas"][dir]
	if outro >= 0:
		var od: Dictionary = andar["salas"][outro]
		if not od.has("secretas_abertas"):
			od["secretas_abertas"] = {}
		od["secretas_abertas"][GeradorAndar.OPOSTA[dir]] = true
	var p := sala.pos_porta(dir)
	_poeira(p, 2.0)
	_explosao(p + Vector3(0, 1.0, 0), ["meteoro"], 1.2)
	Som.tocar("morte_desmoronar", p, 0.0)
	tremer(0.7)
	_mostrar_titulo("Uma passagem secreta", "A parede desaba. Algo foi escondido aqui.")
	_sinalizar_portas()
	_minimapa.atualizar(andar, sala.def["id"])


func _usar_evento() -> void:
	var tipo := sala.evento_tipo
	sala.evento_tipo = ""
	sala.def["evento_usado"] = true
	for n in sala.evento_nos:
		if is_instance_valid(n):
			if n is OmniLight3D:
				(n as OmniLight3D).light_energy *= 0.2
			else:
				n.queue_free()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	match tipo:
		"altar":
			_vida_sacrificada += 3
			vida = mini(vida, _vida_max())
			sala.largar_item(Itens.gerar(rng, _numero, 3), sala.evento_pos + Vector3(0, 0, 1.2), 0.6)
			_explosao(sala.evento_pos + Vector3(0, 1.0, 0), ["fogo", "abismo"], 1.0)
			Som.tocar("jogador_dano", null, -2.0, 0.7)
			Som.tocar("despertar", sala.evento_pos, -4.0, 0.7)
			_mostrar_titulo("O altar bebe", "Você perde 3 de vida máxima. Algo raro cai sobre a pedra.")
		"fonte":
			var r := rng.randf()
			if r < 0.4:
				vida = _vida_max()
				frascos = mini(frascos + 1, frascos_max())
				_soltar_almas(sala.evento_pos, 15)
				_mostrar_titulo("A fonte abençoa", "Vida cheia, um gole a mais no frasco e almas no ar.")
				Som.tocar("cura", null, 0.0)
			elif r < 0.75:
				_maldito = true
				_soltar_almas(sala.evento_pos, 25)
				_mostrar_titulo("A fonte amaldiçoa", "Até você morrer, cada golpe dói mais. Mas as almas vieram.")
				Som.tocar("el_abismo", null, 0.0, 0.7)
			else:
				andar["revelado"] = true
				_minimapa.revelar = true
				_minimapa.atualizar(andar, sala.def["id"])
				_soltar_almas(sala.evento_pos, 10)
				_mostrar_titulo("Visões", "Por um instante você vê o andar inteiro. [M] abre o mapa.")
				Som.tocar("despertar", null, -2.0, 1.2)
		"prisioneiro":
			if rng.randf() < 0.7:
				_frascos_extra += 1
				frascos += 1
				andar["revelado"] = true
				_minimapa.revelar = true
				_minimapa.atualizar(andar, sala.def["id"])
				_mostrar_titulo("“Obrigado...”", "Ele te dá um frasco a mais e desenha o andar no chão. [M] abre o mapa.")
				Som.tocar("cura", null, -4.0, 1.2)
			else:
				var e := invocar("explorador_caido", sala.evento_pos)
				e["recarga"] = 0.3
				flutuante(sala.evento_pos + Vector3(0, 2.0, 0), "Tolo!", Color(1, 0.3, 0.2))
				Som.tocar("perigo", sala.evento_pos, 0.0)
				_mostrar_titulo("", "Ele já estava corrompido.")


func _aplicar_escuridao() -> void:
	var b := Biomas.por_id(andar.get("bioma", "gelo"))
	var trevas := sala.escuro and not _buffs.has("sinal")
	if _env:
		_env.ambient_light_energy = 0.0 if trevas else 0.45
		_env.volumetric_fog_density = 0.03 if trevas else 0.025
		_env.ambient_light_color = b["ambiente"]
		_env.background_energy_multiplier = 0.0 if trevas else 1.0
	if _lua:
		_lua.visible = not trevas
	var luz_extra := bolsa.stat("luz")
	if _lanterna:
		# só um halo fraquinho em volta do corpo: o resto é o farol
		_lanterna.light_energy = 0.35 + 0.1 * luz_extra if trevas else 0.0
		_lanterna.visible = trevas
		_lanterna.shadow_enabled = false
		_lanterna.omni_range = 1.8 + 0.3 * luz_extra
	if _contorno:
		_contorno.light_energy = 0.15 if trevas else 0.9
		_contorno.omni_range = 1.4 if trevas else 3.2
	if _farol:
		_farol.visible = trevas
		_farol.light_energy = 7.0 + 1.5 * luz_extra
		_farol.spot_range = 9.0 + 1.5 * luz_extra
		_farol.spot_angle = 28.0 + 3.0 * luz_extra
	if Sala._material_agua:
		Sala._material_agua.set_shader_parameter("brilho_interno", 0.0 if trevas else 0.25)
	if trevas:
		# apaga tudo que a sala acendeu (tochas, velas, cristais): breu total
		for luz in sala.find_children("*", "Light3D", true, false):
			if not _dentro_de_rig(luz):
				(luz as Light3D).visible = false


func _dentro_de_rig(n: Node) -> bool:
	var p := n.get_parent()
	while p and p != sala:
		if p is RigVoxel:
			return true
		p = p.get_parent()
	return false


## Salas escuras: os olhos dos bichos acendem quando eles te veem.
func _olhos_no_escuro() -> void:
	if sala == null:
		return
	var trevas := sala.escuro and not _buffs.has("sinal")
	for e in sala.inimigos:
		var ve: bool = trevas and e.get("estado_ia", "") == "combate" and e["hp"] > 0
		var olhos: Node3D = e.get("_olhos")
		if ve and not is_instance_valid(olhos):
			e["_olhos"] = _criar_olhos(e)
		elif not ve and is_instance_valid(olhos):
			olhos.queue_free()
			e.erase("_olhos")


func _criar_olhos(e: Dictionary) -> Node3D:
	var rig: RigVoxel = e["rig"]
	var alvo: Node3D = rig.no_parte("cabeca")
	if alvo == null:
		alvo = rig.no_parte("tronco")
	if alvo == null:
		alvo = rig
	# acha a frente da cabeça pela caixa da malha
	var caixa := AABB(Vector3(-0.2, 0.6, -0.2), Vector3(0.4, 0.4, 0.4))
	var achou := false
	for filho in alvo.get_children():
		if filho is MeshInstance3D:
			var c: AABB = (filho as MeshInstance3D).transform * (filho as MeshInstance3D).get_aabb()
			caixa = c if not achou else caixa.merge(c)
			achou = true
	var cor := Color(4.0, 0.7, 0.25)
	var grupo: String = e.get("grupo", "")
	if grupo in ["Abismo", "Espíritos"] or e["perfil"].get("elemento", "") == "abismo":
		cor = Color(2.6, 0.8, 4.0)
	elif grupo == "Golens":
		cor = Color(0.6, 2.6, 4.0)
	var raiz := Node3D.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = cor
	var tam := clampf(caixa.size.x * 0.12, 0.035, 0.12)
	var y := caixa.position.y + caixa.size.y * 0.62
	var z := caixa.end.z + 0.01
	var cx := caixa.get_center().x
	for lado in [-1.0, 1.0]:
		var olho := MeshInstance3D.new()
		var cubo := BoxMesh.new()
		cubo.size = Vector3(tam, tam * 0.7, tam * 0.4)
		cubo.material = mat
		olho.mesh = cubo
		olho.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		olho.position = Vector3(cx + lado * caixa.size.x * 0.22, y, z)
		raiz.add_child(olho)
	var luz := OmniLight3D.new()
	luz.light_color = Color(cor.r, cor.g, cor.b).clamp() if false else Color(minf(cor.r, 1.0), minf(cor.g, 1.0), minf(cor.b, 1.0))
	luz.light_energy = 0.7 * ideias.mult_olhos()
	luz.omni_range = 1.3 * sqrt(ideias.mult_olhos())
	luz.position = Vector3(cx, y, z + 0.15)
	raiz.add_child(luz)
	alvo.add_child(raiz)
	# acendem de repente, como quem abre os olhos
	raiz.scale = Vector3(1, 0.05, 1)
	raiz.create_tween().tween_property(raiz, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK)
	return raiz


## Visível no escuro? (o HUD só marca inimigos dentro da luz)
func inimigo_visivel(e: Dictionary) -> bool:
	if not sala.escuro or _buffs.has("sinal") or e.get("_sinal", false):
		return true
	var pos: Vector3 = (e["rig"] as RigVoxel).position
	var d := _dist_chao(pos)
	if d < 2.0 or e.get("estado_ia", "") == "combate":
		return true
	var para := Vector3(pos.x - jogador.position.x, 0, pos.z - jogador.position.z).normalized()
	return d < 9.0 + 1.5 * bolsa.stat("luz") and para.dot(_frente()) > cos(deg_to_rad(20.0 + 1.5 * bolsa.stat("luz")))


func _gelo(delta: float) -> void:
	if sala.gelo_fino.is_empty():
		return
	var c := sala._celula(jogador.position.x, jogador.position.z)
	for g in sala.gelo_fino:
		if g.get("quebrado", false):
			continue
		if g["c"] == c and _altura <= 0.0:
			var antes: float = g["t"]
			g["t"] += delta
			if antes < 0.35 and g["t"] >= 0.35:
				(g["no"] as MeshInstance3D).mesh = Sala.placa_gelo(g.get("semente", 0), 1)
				_poeira(g["pos"] + Vector3(0, 0.4, 0), 0.4)
				Som.tocar("bloqueio", g["pos"], -4.0, 1.8)
				_dica("gelo_fino", "Gelo fino! Saia logo... ou caia direto no próximo andar, longe da corda.")
			if antes < 0.8 and g["t"] >= 0.8:
				Som.tocar("bloqueio", g["pos"], -2.0, 1.5)
				(g["no"] as MeshInstance3D).mesh = Sala.placa_gelo(g.get("semente", 0), 2)
				tremer(0.15)
			if g["t"] >= 1.3:
				_quebrar_gelo(g, true)
				return
		else:
			g["t"] = maxf(0.0, g["t"] - delta * 0.15)
		# golens pesados quebram o gelo na hora e caem
		for e in sala.inimigos.duplicate():
			var rig: RigVoxel = e["rig"]
			if e.get("grupo", "") == "Golens" and rig.locomocao != RigVoxel.Locomocao.FLUTUANTE and sala._celula(rig.position.x, rig.position.z) == g["c"]:
				_quebrar_gelo(g, false)
				_mostrar_titulo("", "O gelo cede sob o peso do golem.")
				ia._cancelar(e)
				e["hp"] = 0
				_matar(e)
				break


func _quebrar_gelo(g: Dictionary, jogador_cai: bool) -> void:
	g["quebrado"] = true
	if not sala.def.has("gelo_quebrado"):
		sala.def["gelo_quebrado"] = []
	sala.def["gelo_quebrado"].append(g["c"])
	sala.chao.erase(g["c"])
	(g["no"] as Node3D).visible = false
	# cacos de gelo voando
	var cacos: Array = []
	for k in 70:
		var q: Vector3 = g["pos"] + Vector3(randf_range(-0.95, 0.95), 0.3, randf_range(-0.95, 0.95))
		var cor := Color("#2f6f96").lerp(Color("#e4f6ff"), randf()).srgb_to_linear()
		cor.a = 0.2
		cacos.append([q, cor])
	Lascas.soltar(sala, cacos, 0.1, Vector3.UP, 0.4, Color(0.5, 0.8, 1.0), 0.3)
	_explosao(g["pos"] + Vector3(0, 0.4, 0), ["gelo"], 1.2)
	Som.tocar("morte_estilhacar", g["pos"], 0.0)
	tremer(0.5)
	if jogador_cai:
		_cair_pelo_gelo()


func _cair_pelo_gelo() -> void:
	_transicao = true
	_mostrar_titulo("O gelo quebra", "")
	var tw := create_tween()
	tw.tween_property(jogador, "position:y", -3.0, 0.6).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(_fade, "color:a", 1.0, 0.6)
	tw.tween_callback(func():
		_numero += 1
		vida = maxi(1, vida - 3)
		_caindo = true
		_novo_andar()
		_mostrar_titulo("Você caiu pelo gelo", "Andar %d. Longe da corda, ferido, sem saber onde está." % _numero))
	tw.tween_property(_fade, "color:a", 0.0, 0.8)
	tw.tween_callback(func(): _transicao = false)


func _clima(delta: float) -> void:
	eventos.processar(delta)


func _id_acampamento() -> int:
	for s2 in andar["salas"]:
		if s2["tipo"] == "acampamento":
			return s2["id"]
	return andar["inicio"]


func _ativar_elevador() -> void:
	if not andar.has("elevadores"):
		andar["elevadores"] = []
	andar["elevadores"].append(sala.def["id"])
	Som.tocar("porta", sala.elevador_pos, 0.0, 0.6)
	Som.tocar("bau", sala.elevador_pos, -4.0, 0.7)
	tremer(0.3)
	_mostrar_titulo("Elevador ativado", "As correntes rangem. Agora dá para voltar ao acampamento daqui, e descer de lá até aqui.")


func _usar_elevador(destino: int) -> void:
	if coop and coop.cliente():
		coop.pedir_sala(destino, "")
		return
	if coop:
		coop.anunciar_sala(destino, "")
	_transicao = true
	Som.tocar("descer", null, -4.0, 1.2)
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.4)
	tw.tween_callback(func():
		_entrar_sala(destino, "")
		if sala.elevador_pos != Vector3.INF:
			jogador.position = sala.elevador_pos + Vector3(0, 0.2, 1.4)
		_posicionar_camera(1.0))
	tw.tween_property(_fade, "color:a", 0.0, 0.5)
	tw.tween_callback(func(): _transicao = false)


## Patrulhas andam de sala em sala; quando chegam onde você está, entram pela porta.
func _patrulhas(delta: float) -> void:
	for p: Dictionary in andar.get("patrulhas", []):
		if (p["nomes"] as Array).is_empty():
			continue
		p["t"] -= delta
		if p["t"] > 0.0:
			continue
		p["t"] = randf_range(22.0, 38.0)
		var aqui: bool = p["sala"] == sala.def["id"]
		if aqui:
			# só sai se ninguém do grupo estiver lutando
			var membros := sala.inimigos.filter(func(e): return e.get("patrulha") == p)
			if membros.any(func(e): return e.get("estado_ia", "") == "combate"):
				continue
		var de: Dictionary = andar["salas"][p["sala"]]
		var opcoes: Array = []
		for d: String in de["portas"]:
			var viz: int = de["portas"][d]
			if viz == -1 or de.get("secretas", {}).get(d, false):
				continue
			if andar["salas"][viz]["tipo"] in GeradorAndar.COMUNS:
				opcoes.append([d, viz])
		if opcoes.is_empty():
			continue
		var escolha: Array = opcoes[randi() % opcoes.size()]
		if aqui:
			for e in sala.inimigos:
				if e.get("patrulha") == p:
					e["saindo"] = true
					e["rumo"] = sala.pos_porta(escolha[0])
		p["sala"] = escolha[1]
		if p["sala"] == sala.def["id"]:
			# entram pela porta que liga à sala de onde vieram
			var porta := ""
			for d: String in sala.def["portas"]:
				if sala.def["portas"][d] == de["id"]:
					porta = d
			if porta != "":
				for i in (p["nomes"] as Array).size():
					var e := _membro_patrulha(p, i, sala.pos_entrada(porta))
					e["rumo"] = sala.ponto_livre()
				_avisar_item("Passos e uma lanterna se aproximam...")


func _patrulha_na_sala() -> void:
	for p: Dictionary in andar.get("patrulhas", []):
		if p["sala"] == sala.def["id"]:
			for i in (p["nomes"] as Array).size():
				var pos := sala.ponto_livre() + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))
				_membro_patrulha(p, i, pos)


func _membro_patrulha(p: Dictionary, i: int, pos: Vector3) -> Dictionary:
	var e := invocar(p["nomes"][i], pos, false)
	e["patrulha"] = p
	var rig: RigVoxel = e["rig"]
	var lanterna := OmniLight3D.new()
	lanterna.light_color = Color("#ffb060")
	lanterna.light_energy = 1.4
	lanterna.omni_range = 3.8
	lanterna.position = Vector3(0.4, 1.2, 0.3)
	rig.add_child(lanterna)
	return e


func patrulha_saiu(e: Dictionary) -> void:
	ia._cancelar(e)
	sala.inimigos.erase(e)
	var rig: RigVoxel = e["rig"]
	var tw := rig.create_tween()
	tw.tween_property(rig, "scale", Vector3(0.05, 0.05, 0.05), 0.3)
	tw.tween_callback(rig.queue_free)


func _invadir(porta: String, primeira: bool) -> void:
	var inv: Dictionary = andar["invasor"]
	# entra pela porta mais longe de você (ou atrás de você, se te seguiu)
	var pos := sala.ponto_livre()
	var melhor := -1.0
	for dir: String in Sala.DIRS:
		if not sala.tem_porta(dir):
			continue
		var p := sala.pos_entrada(dir)
		var dist := p.distance_to(jogador.position)
		if (not primeira and dir == porta):
			dist += 100.0
		if dist > melhor:
			melhor = dist
			pos = p
	var rig := ModelosVoxel.rig("explorador_corrompido")
	rig.position = pos + Vector3(0, 0.2, 0)
	sala.add_child(rig)
	if not inv.has("caido") and not _caidos.is_empty():
		inv["caido"] = _caidos.back()
	var caido: Dictionary = inv.get("caido", {})
	var arma_dele: Dictionary = caido.get("arma", {})
	if arma_dele.is_empty() or arma_dele.get("base", "") == "arco":
		arma_dele = Itens._montar("espada", "osso_abismo", 3, [], [], 13)
	var espada := MeshInstance3D.new()
	espada.mesh = ModelosItens.malha(arma_dele)
	espada.position = Vector3(-0.05, -0.62, 0.05)
	espada.rotation = Vector3(PI * 0.5, 0, 0)
	rig.no_parte("braco_d").add_child(espada)
	rig.arma = "corpo"
	var e := {"rig": rig, "indice": -1, "nome": "explorador_corrompido", "hp": 1, "recarga": 1.2, "invasor": true}
	sala.inimigos.append(e)
	ia.iniciar(e)
	e["subtitulo"] = "INVASOR · APRENDE COMO VOCÊ LUTA"
	if not caido.is_empty():
		var pas: Dictionary = caido["passivas"]
		e["titulo"] = "Explorador nº %d, Corrompido" % caido["n"]
		e["subtitulo"] = "SEU EXPLORADOR CAÍDO · LUTA COMO VOCÊ"
		e["hp_max"] += roundi(pas.get("vida", 0.0) * 2.0)
		e["mult_dano"] *= 1.0 + pas.get("dano_pct", 0.0) + 0.1 * pas.get("dano", 0.0)
		e["postura_max"] *= 1.0 + pas.get("postura_pct", 0.0)
		e["hp"] = e["hp_max"]
	if inv.has("hp"):
		e["hp"] = clampi(inv["hp"], 1, e["hp_max"])
	if inv.has("mente"):
		var mente: Corrompido = inv["mente"]
		mente.e = e
		e["mente"] = mente
	else:
		e["mente"] = Corrompido.new(ia, self, e)
		inv["mente"] = e["mente"]
	ia.alertar(e, false)
	rig.rotation.y = atan2(jogador.position.x - pos.x, jogador.position.z - pos.z)
	_explosao(rig.position + Vector3(0, 1.0, 0), ["abismo"], 1.6)
	Som.tocar("teleporte", rig.position, 0.0, 0.7)
	Som.tocar("perigo", null, -4.0, 0.6)
	tremer(0.5)
	if primeira:
		_mostrar_titulo("Um explorador corrompido invadiu", "Ele te observa. Ele aprende. Ele vai te seguir.")
	if _auto:
		print("[bot] o corrompido invadiu (hp %d)" % e["hp"])


func _invasor_morreu(e: Dictionary) -> void:
	var inv: Dictionary = andar["invasor"]
	inv["estado"] = "morto"
	(e["mente"] as Corrompido).morreu()
	var rig: RigVoxel = e["rig"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_seed, _numero, "espolio"])
	sala.largar_item(Itens.gerar(rng, _numero, 3), rig.position)
	var caido: Dictionary = inv.get("caido", {})
	if not caido.get("arma", {}).is_empty():
		var de_volta: Dictionary = caido["arma"].duplicate(true)
		sala.largar_item(de_volta, rig.position, 1.2)
		_caidos.erase(caido)
	_soltar_moedas_elite(rig.position, _numero * 3)
	_mostrar_titulo("O Corrompido caiu", "O que ele aprendeu morre com ele. Por enquanto.")
	if _auto:
		print("[bot] derrotou o corrompido")


func _ao_narrar_andar(nome: String, intro: String) -> void:
	_atualizar_hud_andar()
	if _auto or not _captura.is_empty():
		print("[narrador] andar: %s — %s" % [nome, intro])
	if _tempo_na_sala < 3.0 and sala and sala.def["id"] == andar["inicio"]:
		_mostrar_titulo(nome, intro)


func _ao_narrar_sala(id: int) -> void:
	var def: Dictionary = andar["salas"][id]
	if _auto or not _captura.is_empty():
		print("[narrador] sala %d (%s): %s — %s | %s" % [id, def["tipo"], def["titulo"], def["descricao"], def.get("sussurro", "")])
	# se o jogador acabou de entrar nela, troca o título na tela
	if sala and sala.def["id"] == id and _tempo_na_sala < 2.5 and id != andar["inicio"]:
		_mostrar_titulo(def["titulo"], def["descricao"])


func _atravessar(dir: String) -> void:
	var destino: int = sala.def["portas"][dir]
	ideias.ao_atravessar(dir)
	if coop and coop.cliente():
		coop.pedir_sala(destino, GeradorAndar.OPOSTA[dir])
		return
	if coop and coop.host():
		# o grupo vota: a porta só abre quando todos de pé escolherem
		if _voto_cd <= 0.0:
			_voto_cd = 1.0
			coop.votar(coop.meu_id(), destino, GeradorAndar.OPOSTA[dir])
		return
	ir_para_sala(destino, GeradorAndar.OPOSTA[dir], dir)


## Vai para outra sala (no co-op, o anfitrião leva o grupo inteiro).
func ir_para_sala(destino: int, porta: String, dir := "") -> void:
	if coop and coop.host():
		coop.anunciar_sala(destino, porta)
	_alvo_porta = ""
	_caminho.clear()
	if _auto:
		print("[bot] %s -> sala %d (%s)" % [dir, destino, andar["salas"][destino]["tipo"]])
	_transicao = true
	jogador.tocar(E.PARADO)
	Som.tocar("porta", null, -6.0)
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.22)
	tw.tween_callback(func(): _entrar_sala(destino, porta))
	tw.tween_property(_fade, "color:a", 0.0, 0.3)
	tw.tween_callback(func(): _transicao = false)


func _descer() -> void:
	if coop and coop.cliente() and not _descida_autorizada:
		coop.pedir_descer()
		return
	_descida_autorizada = false
	if coop and coop.host():
		coop.anunciar_descida()
	_transicao = true
	Som.tocar("descer", null, -2.0)
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.6)
	tw.tween_callback(func():
		_numero += 1
		frascos = frascos_max()
		_novo_andar())
	tw.tween_property(_fade, "color:a", 0.0, 0.8)
	tw.tween_callback(func(): _transicao = false)


# --- Laço ---------------------------------------------------------------------

func _process(delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	_processar(delta)
	if _painel.visible and _cartao.visible:
		_seguir_cartao()
	if _perf:
		_perf_script += Time.get_ticks_usec() - t0
		_medir(delta)


func _processar(delta: float) -> void:
	# trava de segurança: câmera lenta/hitstop nunca passam do prazo
	if Engine.time_scale != 1.0 and Time.get_ticks_msec() > maxi(_lenta_ate, _hitstop_ate) + 120:
		Engine.time_scale = 1.0
	_tempo += delta
	_tempo_na_sala += delta
	_tempo_andar += delta
	_invulneravel -= delta
	_voto_cd -= delta
	_acao_t -= delta
	_recarga_rolar -= delta
	_buffer_t -= delta
	_lento_gelo -= delta
	if cambaleio > 0.0:
		cambaleio -= delta
		if cambaleio <= 0.0:
			cambaleio = 0.0
			postura = 45.0
	vinheta = move_toward(vinheta, 0.0, delta * 1.6)
	ruido = move_toward(ruido, _ruido_base(), delta * 5.0)
	_recuperar_postura(delta)
	_processar_buffs(delta)
	_processar_folego(delta)
	_processar_fogueira(delta)
	var livre := not _transicao and not _morto and not _inv_aberto and not _loja_aberta and not (coop and _ui_cheia()) and not ideias.modal_aberto()
	if livre:
		_segurar_clique(delta)
		_mover_jogador(delta)
		_processar_zonas(delta)
		_fisica_pulo(delta)
		_pegar_bolsa_do_chao()
		_pegar_moedas()
		_executar_buffer()
		if _auto:
			_defesa_bot()
	jogador.guarda = livre and _guardando and _pode_guardar()
	if _acao_t <= 0.0 and _rolando <= 0.0 and jogador.velocidade != 1.0:
		jogador.velocidade = 1.0
	if not _transicao:
		_atualizar_tiros(delta)
	if coop:
		coop.processar(delta)
	ideias.processar(delta)
	if _tempo_na_sala > 0.8:
		if coop == null or coop.host():
			ia.processar(delta)
		armadilhas.processar(delta)
	_observar_estilo()
	if not _morto and not _transicao and sala:
		if coop == null:
			_gelo(delta)
		_clima(delta)
		_olhos_no_escuro()
		if coop == null or coop.host():
			_patrulhas(delta)
	_orientar_escudo()
	if _hud_ajuda:
		_ajuda_t -= delta
		_hud_ajuda.modulate.a = clampf(_ajuda_t / 2.0, 0.0, 1.0) if _captura.is_empty() else 1.0
	if _hud_almas and almas >= ArvorePassiva.custo(alocados):
		_hud_almas.modulate = Color(1, 1, 1).lerp(Color(1.4, 1.2, 1.8), 0.5 + 0.5 * sin(_tempo * 4.0))
	elif _hud_almas:
		_hud_almas.modulate = Color.WHITE
	Som.combate(1.0 if ia.em_combate() and not _morto else 0.0)
	_animar_bolsa(delta)
	_atualizar_rastro(delta)
	if sala and _minimapa:
		_minimapa.jogador_em(Vector2(jogador.position.x / maxf(1.0, sala.w), jogador.position.z / maxf(1.0, sala.d)), jogador.rotation.y)
	_posicionar_camera(delta)
	_avisos()
	if _acao_teste != "" and not _acao_feita and _tempo > 0.3:
		_acao_feita = true
		match _acao_teste:
			"lado": _atacar()
			"reves":
				_combo = 1
				_fim_ultimo_golpe = _tempo
				_atacar()
			"giro":
				_combo = 2
				_fim_ultimo_golpe = _tempo
				_atacar()
			"carga": _clique_t = 0.0
			"forte": _soltar_forte(1.0)
			"mergulho":
				_pular()
				get_tree().create_timer(0.2).timeout.connect(_atacar)
			"pulo": _pular()
			"arremesso": _arremessar()
			"deslize", "rolar": _esquivar()
			"guarda": _guarda_apertar()
			"beber":
				vida = 4
				_beber()
			"agachar": _alternar_agachar()
			"soco":
				jogador.bolsa_na_mao = false
				_atacar()
			"inventario":
				for base in ["espada", "brasa_viva", "cristal_gelo", "machado"]:
					var rng := RandomNumberGenerator.new()
					rng.seed = hash(base)
					bolsa.adicionar(Itens.gerar(rng, 4, 2, base))
				var rng_g := RandomNumberGenerator.new()
				rng_g.seed = 9
				for i in 5:
					bolsa.guardar_estoque(Itens.gema_aleatoria(rng_g, 3))
				bolsa.guardar_estoque(Itens.gerar(rng_g, 4, 3, "machado"))
				Itens.fundir(bolsa.equipado["bolso"], Itens.gema("raio", 2))
				_atualizar_bolsa()
				_alternar_inventario()
			"fogueira":
				var rng_f := RandomNumberGenerator.new()
				rng_f.seed = 9
				for i in 5:
					bolsa.guardar_estoque(Itens.gema_aleatoria(rng_f, 3))
				Itens.fundir(bolsa.equipado["bolso"], Itens.gema("fogo", 1))
				vida = 3
				_sentar(jogador.position + Vector3(0.8, 0, 0.8))
			"escudo":
				var rng_e := RandomNumberGenerator.new()
				rng_e.seed = 3
				bolsa.equipado["bolso"] = Itens.gerar(rng_e, 2, 1, "espada")
				bolsa.equipado["escudo"] = Itens.gerar(rng_e, 3, 2, "escudo_redondo")
				bolsa.guardar_estoque(Itens.gerar(rng_e, 3, 2, "pavese"))
				bolsa.guardar_estoque(Itens.gerar(rng_e, 3, 2, "broquel"))
				arma_ativa = true
				_atualizar_bolsa()
				_guardando = true
				if OS.get_cmdline_user_args().has("--inv=1"):
					_alternar_inventario()
			"corrompido":
				pass
			"testar_ideias":
				_testar_ideias()
			"ataques":
				_testar_ataques()
			"totem":
				# um totem de fogo do lado do explorador, cuspindo para perto dele
				var pt := jogador.position + Vector3(-2.2, 0, -0.6)
				pt.y = 0.0
				sala.armadilhas.append({"tipo": "jato", "pos": pt, "dir": Vector3(1, 0, 0), "fase": 3.1})
				armadilhas.preparar(sala)
				for b in ["bomba_brasa", "facas", "oleo_brasa"]:
					bolsa.guardar_cinto(Itens.consumivel(b))
				_atualizar_bolsa()
			"arco":
				var rng_a := RandomNumberGenerator.new()
				rng_a.seed = 5
				bolsa.equipado["bolso"] = Itens.gerar(rng_a, 2, 1, "arco")
				arma_ativa = true
				_atualizar_bolsa()
				_clique_t = 0.0
			"lascas":
				await get_tree().create_timer(0.7).timeout
				for e in sala.inimigos:
					var r: RigVoxel = e["rig"]
					if e == sala.inimigos[0]:
						r.position = jogador.position + Vector3(0.9, 0, 1.1)
					var d := (jogador.position - r.position).normalized()
					for k in 3:
						_arrancar(e, -d.rotated(Vector3.UP, randf_range(-0.6, 0.6)), roundi(e["hp_max"] * 0.25), k == 2)
			"aniquilar":
				await get_tree().create_timer(0.7).timeout
				if not sala.inimigos.is_empty():
					var e: Dictionary = sala.inimigos[0]
					_ferir(e, ((e["rig"] as RigVoxel).position - jogador.position).normalized(), 999, true)
			"cinto", "bomba", "faca", "oleo":
				for b in ["bomba_gelo", "facas", "oleo_brasa"]:
					bolsa.guardar_cinto(Itens.consumivel(b))
				match _acao_teste:
					"bomba": _usar_cinto(0)
					"faca": _usar_cinto(1)
					"oleo": _usar_cinto(2)
			"gelo":
				if not sala.gelo_fino.is_empty():
					jogador.position = sala.gelo_fino[0]["pos"] + Vector3(0, 0.2, 0)
					_vel = Vector3.ZERO
			"secreta":
				if not sala.paredes_secretas.is_empty():
					_checar_secretas(sala.pos_porta(sala.paredes_secretas[0]["dir"]), 1.0)
			"evento":
				if sala.evento_tipo != "":
					_usar_evento()
			"mapa":
				for s2 in andar["salas"]:
					s2["visitada"] = not s2.get("segredo", false)
				_mapa.abrir()
			"arvore":
				almas = 60
				for id in [1, 2]:
					alocados[id] = true
				_aplicar_passivas()
				_arvore_ui.abrir()
			"loja":
				moedas = 200
				_atualizar_moedas()
				_abrir_loja()
	if not _captura.is_empty() and _tempo >= _tempo_captura:
		get_viewport().get_texture().get_image().save_png(_captura)
		print("Captura salva em ", _captura)
		get_tree().quit()


func _exit_tree() -> void:
	PreAquecer.esperar()
	Engine.time_scale = 1.0
	get_tree().paused = false
	if coop:
		Rede.sair()


## Qualidade gráfica (menu de pausa): névoa, SSAO, antisserrilhado, sombras.
func aplicar_graficos() -> void:
	EfeitosTela.ajustar_luzes(self)
	Graficos.aplicar(self, _env)
	Visual.aplicar(_env)
	if _efeitos:
		_efeitos.aplicar_qualidade()
	_sonda_reflexo()


## Reflexo da sala inteira (chão polido, água, metal): uma sonda por sala.
func _sonda_reflexo() -> void:
	if is_instance_valid(_sonda):
		_sonda.queue_free()
	_sonda = null
	if sala == null or Graficos.atual() < 2 or OS.get_environment("SEM_SONDA") != "":
		return
	_sonda = ReflectionProbe.new()
	_sonda.size = Vector3(sala.w * 2.0 + 1.0, 6.0, sala.d * 2.0 + 1.0)
	_sonda.position = Vector3(0, 1.5, 0)
	_sonda.box_projection = true
	_sonda.interior = true
	_sonda.update_mode = ReflectionProbe.UPDATE_ONCE
	_sonda.intensity = 0.8
	_sonda.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	sala.add_child(_sonda)


## Desenha uma vez cada efeito (escondido sob o chão, durante o título do
## andar) para o Godot compilar os shaders antes do combate, sem engasgar.
func _aquecer_efeitos() -> void:
	if sala == null or not _captura.is_empty():
		return
	var p := jogador.position + Vector3(0, -0.6, 0)
	for el: String in Bolsa.ELEMENTOS:
		_explosao(p, [el], 0.3)
	_faiscas(p, 0.4)
	_poeira(p, 0.4)
	flutuante(p, "·", Color(1, 1, 1, 0.01))
	var agua := Sala._agua(Vector2(0.4, 0.4))
	sala.add_child(agua)
	agua.position = p
	# shader dos destroços (primeira morte)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	var cubo := BoxMesh.new()
	cubo.size = Vector3.ONE * 0.05
	mm.mesh = cubo
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D(Basis(), p))
	var dest := MultiMeshInstance3D.new()
	dest.multimesh = mm
	var mat_d := ShaderMaterial.new()
	mat_d.shader = load("res://assets/shaders/destrocos.gdshader")
	dest.material_override = mat_d
	sala.add_child(dest)
	var marcas := [agua, dest, ia._marca_chao(p, 0.5, 0.1, true), ia._marca_chao(p, 0.5, 0.1, false),
		ia._marca_linha(p, Vector3.FORWARD, 1.0, 0.1, false), ia._marca_linha(p, Vector3.FORWARD, 1.0, 0.1, true)]
	await get_tree().create_timer(0.3).timeout
	for mk: Node3D in marcas:
		if is_instance_valid(mk):
			ia._marcas.erase(mk)
			mk.queue_free()


func _medir(delta: float) -> void:
	_perf_t += delta
	_perf_n += 1
	_perf_soma += delta
	_perf_pior = maxf(_perf_pior, delta)
	if delta > 0.05:
		print("[perf] PICO %.0f ms  t=%.1f  sala=%d  inimigos=%d  morto=%s" % [delta * 1000.0, _tempo, sala.def["id"] if sala else -1, sala.inimigos.size() if sala else 0, _morto])
	if _perf_t < 3.0:
		return
	var luzes := get_tree().root.find_children("*", "Light3D", true, false).size()
	var part := get_tree().root.find_children("*", "CPUParticles3D", true, false).size()
	print("[perf] script %.2f ms/quadro" % (_perf_script / 1000.0 / _perf_n))
	_perf_script = 0
	print("[perf] med %.1f ms  pior %.1f ms  fps %d  nós %d  luzes %d  partículas %d  draw %d  prims %dk  proc %.2f ms" % [
		_perf_soma / _perf_n * 1000.0, _perf_pior * 1000.0, Engine.get_frames_per_second(),
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT), luzes, part,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000,
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0])
	_perf_t = 0.0
	_perf_n = 0
	_perf_soma = 0.0
	_perf_pior = 0.0


## Ruído parado/andando (agachado quase não faz barulho).
func _ruido_base() -> float:
	var andando := _vel.length() > 0.3
	var mult := maxf(0.3, 1.0 - _passiva("furtivo") * 0.6)
	var agua := 1.8 if _na_agua else 1.0  # chapinhar denuncia
	if agachado:
		return (0.9 if andando else 0.0) * mult * agua
	return (2.8 if andando else 0.7) * mult * agua


func _observar_estilo() -> void:
	if ataque_id != _estilo_ultimo["ataque"]:
		_estilo_ultimo["ataque"] = ataque_id
		estilo["ataque"] += 1
		if _usando_arma() and _arma().get("base", "") in ["arco", "cajado"]:
			estilo["longe"] += 1
	if _aparar_t != _estilo_ultimo["aparo"]:
		_estilo_ultimo["aparo"] = _aparar_t
		estilo["aparo"] += 1
	if (_rolando > 0.0) and not _estilo_ultimo["rola"]:
		estilo["rola"] += 1
	_estilo_ultimo["rola"] = _rolando > 0.0
	if _bebendo and not _estilo_ultimo["frasco"]:
		estilo["frasco"] += 1
	_estilo_ultimo["frasco"] = _bebendo


func _recuperar_postura(delta: float) -> void:
	_t_postura += delta
	if _t_postura > 1.0 and cambaleio <= 0.0 and postura > 0.0:
		var taxa := 12.0 if _guardando else 28.0
		taxa *= 0.5 + 0.5 * float(vida) / maxf(1.0, _vida_max())
		postura = maxf(0.0, postura - taxa * delta)


func frascos_max() -> int:
	return maxi(1, FRASCOS_BASE + int(bolsa.passivas.get("frascos", 0.0)) + _frascos_extra)


func _passiva(nome: String) -> float:
	return bolsa.passivas.get(nome, 0.0)


## Árvore nova para um explorador novo (outra seed).
func _nova_arvore() -> void:
	arvore = ArvorePassiva.gerar(hash([_seed, explorador_n, "arvore"]))
	alocados = {0: true}
	_aplicar_passivas()


func _aplicar_passivas() -> void:
	bolsa.passivas = ArvorePassiva.somar(arvore, alocados)
	if jogador:
		_atualizar_bolsa()
	_atualizar_almas()


## Tenta despertar um nó: "ok", "travado" ou "almas".
func despertar_passiva(id: int) -> String:
	if not ArvorePassiva.disponivel(arvore, alocados, id):
		return "travado"
	var custo := ArvorePassiva.custo(alocados)
	if almas < custo:
		return "almas"
	almas -= custo
	alocados[id] = true
	var vida_antes := _vida_max()
	_aplicar_passivas()
	if _vida_max() > vida_antes:
		vida += _vida_max() - vida_antes
	Som.tocar("despertar", null, -2.0, 1.0, 0.04)
	return "ok"


## Desfaz um nó despertado nesta abertura da árvore (devolve as almas).
func desfazer_passiva(id: int) -> void:
	if id == 0 or not alocados.has(id):
		return
	alocados.erase(id)
	almas += ArvorePassiva.custo(alocados)
	_aplicar_passivas()
	vida = mini(vida, _vida_max())


func mult_visao() -> float:
	var m := 1.0 - _passiva("furtivo")
	if sala and sala.escuro and not _buffs.has("sinal"):
		m *= 0.75
	if nevasca and not _buffs.has("sinal"):
		m *= 0.5
	if _buffs.has("eco"):
		m *= 0.25
	if eventos:
		m *= eventos.mult_visao()
	if bolsa.equipado["capacete"].get("base", "") == "capuz_sombrio":
		m *= 0.85
	return maxf(0.2, m)


## Multiplicador de dano das passivas (com a fúria de vida baixa).
func _mult_dano() -> float:
	var m := 1.0 + _passiva("dano_pct")
	if float(vida) / maxf(1.0, _vida_max()) < 0.35:
		m += _passiva("furia_baixa")
	if _buffs.has("amolar"):
		m *= 1.5
	return maxf(0.2, m * ideias.mult_dano())


func _atualizar_almas() -> void:
	if _hud_almas == null:
		return
	var custo := ArvorePassiva.custo(alocados)
	_hud_almas.text = "✦ %d almas do abismo" % almas
	if almas >= custo:
		_hud_almas.text += "   ·   [K] despertar um nó da árvore"


## Almas saem do corpo como fagulhas roxas e voam até o explorador.
func _soltar_almas(origem: Vector3, qtd: int) -> void:
	if eventos:
		qtd *= eventos.mult_almas()
	qtd = roundi(qtd * ideias.mult_almas())
	var n := clampi(qtd, 1, 8)
	for i in n:
		var fag := MeshInstance3D.new()
		var cubo := BoxMesh.new()
		cubo.size = Vector3.ONE * 0.1
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(2.2, 1.2, 4.0)
		cubo.material = mat
		fag.mesh = cubo
		var luz := OmniLight3D.new()
		luz.light_color = Color("#b98cff")
		luz.light_energy = 1.2
		luz.omni_range = 1.5
		fag.add_child(luz)
		sala.add_child(fag)
		var ini := origem + Vector3(randf_range(-0.4, 0.4), 1.0 + randf() * 0.6, randf_range(-0.4, 0.4))
		fag.position = ini
		var topo := ini + Vector3(randf_range(-1.2, 1.2), 1.4 + randf(), randf_range(-1.2, 1.2))
		var parte := qtd / n + (1 if i < qtd % n else 0)
		var tw := fag.create_tween()
		tw.tween_interval(0.25 + i * 0.08)
		tw.tween_method(func(k: float):
			if not is_instance_valid(jogador):
				return
			var alvo := jogador.position + Vector3(0, 1.0, 0)
			var a := ini.lerp(topo, k)
			var b2 := topo.lerp(alvo, k)
			fag.position = a.lerp(b2, k)
			fag.rotation = Vector3(k * 9.0, k * 7.0, 0), 0.0, 1.0, 0.75)
		tw.tween_callback(func():
			almas += parte
			_atualizar_almas()
			Som.tocar("alma", jogador.position, -10.0, 1.0 + randf() * 0.2, 0.0)
			fag.queue_free())


func _soltar_moedas_elite(pos: Vector3, n_andar: int) -> void:
	var qtd := 3 + n_andar * 2
	moedas += qtd
	_atualizar_moedas()
	flutuante(pos + Vector3(0, 2.2, 0), "+%d moedas" % qtd, Color("#ffd36b"))
	Som.tocar("moeda", pos, -4.0)


## Texto que sobe e some sobre um ponto do mundo.
func flutuante(pos: Vector3, texto: String, cor: Color) -> void:
	var l := Label3D.new()
	l.text = texto
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font_size = 64
	l.outline_size = 14
	l.pixel_size = 0.006
	l.modulate = cor
	l.outline_modulate = Color(0, 0, 0, 0.85)
	sala.add_child(l)
	l.position = pos
	var tw := l.create_tween().set_parallel()
	tw.tween_property(l, "position", pos + Vector3(0, 0.9, 0), 1.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(l, "modulate:a", 0.0, 0.6).set_delay(0.8)
	tw.chain().tween_callback(l.queue_free)


func _mover_jogador(delta: float) -> void:
	var entrada := _entrada_bot() if _auto else Input.get_vector("mover_esquerda", "mover_direita", "mover_cima", "mover_baixo")
	var dir := Vector3(entrada.x, 0, entrada.y).rotated(Vector3.UP, YAW_CAMERA)
	if dir.length() > 1.0:
		dir = dir.normalized()
	if _rolando > 0.0:
		_rolando -= delta
		var k := clampf(_rolando / DURACAO_ROLAR, 0.0, 1.0)
		_andar(_rolar_dir * (3.2 + 9.5 * k) * delta)
		if _rolando <= 0.0:
			_invulneravel = maxf(_invulneravel, 0.12)
			# sai do rolamento já correndo (mantém o embalo)
			_vel = _rolar_dir * VELOCIDADE * (0.8 if dir.length() > 0.1 else 0.2)
		_checar_portas()
		return
	var vel_max := VELOCIDADE * (1.0 + bolsa.stat("velocidade")) * (0.85 if _duas_maos() else 1.0) * ideias.mult_velocidade()
	if agachado:
		vel_max = VEL_AGACHADO
	if _guardando and _pode_guardar():
		vel_max = minf(vel_max, VEL_GUARDA)
	if _carregando:
		vel_max *= 0.35
	if _lento_gelo > 0.0:
		vel_max *= 0.55
	if _na_agua:
		vel_max *= 0.7
	if folego <= 0.5:
		vel_max *= 0.75
	if _bebendo:
		vel_max *= 0.45
	elif cambaleio > 0.0:
		vel_max = 0.0
	elif _acao_t > 0.0:
		# golpear não prende no chão: dá para andar devagar (menos com arma pesada)
		var pesada: bool = _usando_arma() and _golpe_da_arma().get("pesado", false)
		vel_max *= (MOB_PREPARO if _tempo < _impacto_em else MOB_RECUPERA) * (0.5 if pesada else 1.0)
	var alvo := dir * vel_max
	var taxa := ACELERACAO if alvo.length() > _vel.length() else FREIO
	_vel = _vel.move_toward(alvo, taxa * delta)
	var passo := _vel + _impulso
	_impulso = _impulso.move_toward(Vector3.ZERO, 24.0 * delta)
	if passo.length() > 0.01:
		_andar(passo * delta)
	# virar: com limite de velocidade (nada de girar na hora)
	# A mira é SEMPRE o mouse (andar de lado/de costas é normal); WASD só move.
	if not _auto:
		if cambaleio <= 0.0:
			var giro := GIRO_LIVRE
			if _carregando or (_acao_t > 0.0 and _tempo < _impacto_em):
				giro = GIRO_PREPARO
			elif _acao_t > 0.0:
				giro = GIRO_PREPARO * 0.5
			elif _guardando and _pode_guardar():
				giro = GIRO_LIVRE * 0.7
			_virar_para_mouse(delta, giro)
	elif dir.length() > 0.1 and _acao_t <= 0.0 and cambaleio <= 0.0:
		_virar_para(dir, GIRO_LIVRE, delta)
	if _vel.length() > 0.25:
		jogador.tocar(E.ANDAR)
	else:
		jogador.tocar(E.PARADO)
	# andando de costas: as pernas andam para trás
	var de_costas := _vel.length() > 0.3 and _vel.normalized().dot(_frente()) < -0.35
	jogador.cadencia = clampf(_vel.length() / 2.4, 0.6, 1.7) * (-0.8 if de_costas else 1.0)
	jogador.corrida = clampf((_vel.length() - 2.2) / 1.1, 0.0, 1.0)
	_passos(delta)
	_checar_portas()


func _virar_para(dir: Vector3, vel_ang: float, delta: float) -> void:
	var alvo := atan2(dir.x, dir.z)
	var dif := wrapf(alvo - jogador.rotation.y, -PI, PI)
	jogador.rotation.y += clampf(dif, -vel_ang * delta, vel_ang * delta)


func _passos(_delta: float) -> void:
	var v := _vel.length()
	# um passo a cada meia volta da perna do rig: som casa com o pé no chão
	var fase := floori((jogador._fase_passo + PI * 0.5) / PI)
	if v < 0.4 or _altura > 0.0:
		_passo_fase = fase
		return
	if fase == _passo_fase:
		return
	_passo_fase = fase
	_pe_esquerdo = not _pe_esquerdo
	var chao := _superficie()
	var vol := -17.0 if agachado else lerpf(-11.0, -5.0, clampf((v - 1.0) / 2.5, 0.0, 1.0))
	if chao == "agua":
		vol += 3.0
	var tom := (0.97 if _pe_esquerdo else 1.03) * (0.92 if bolsa.capacidade() > 6 else 1.0)
	var pe := jogador.position + jogador.global_basis.x * (0.12 if _pe_esquerdo else -0.12)
	Som.tocar("passo_" + chao if Som.existe("passo_" + chao) else "passo", pe, vol, tom, 0.07)
	ideias.passo(pe)
	if chao == "agua" and randf() < 0.7:
		var fx := _fx("agua", "explosao", 0.35)
		fx.position = Vector3(pe.x, 0.3, pe.z)
		sala.add_child(fx)


## De que é feito o chão debaixo do explorador.
func _superficie() -> String:
	if _na_agua:
		return "agua"
	for g in sala.gelo_fino:
		if not g.get("quebrado", false) and g["c"] == sala._celula(jogador.position.x, jogador.position.z):
			return "cristal"
	match andar.get("bioma", "gelo"):
		"gelo": return "neve"
		"cristal": return "cristal"
		"floresta": return "terra"
		"maquinas": return "metal"
		"ossuario", "brasa": return "cascalho"
	return "pedra"


func _andar(passo: Vector3) -> void:
	var p := jogador.position
	# no alto do pulo passa por cima de caixote, barril e outros baixos
	var alto := _altura > 0.3
	var deslizado := sala.desviar_obstaculos(p + passo, 0.35, alto)
	if sala.pode_andar(p + passo, 0.35, false, alto):
		p += passo
	elif deslizado.distance_to(p) < passo.length() * 1.5 + 0.01 and sala.pode_andar(deslizado, 0.35, false, alto):
		p = deslizado
	elif sala.pode_andar(p + Vector3(passo.x, 0, 0), 0.35, false, alto):
		p.x += passo.x
	elif sala.pode_andar(p + Vector3(0, 0, passo.z), 0.35, false, alto):
		p.z += passo.z
	jogador.position = p


func _checar_portas() -> void:
	var saida := sala.saida(jogador.position)
	if saida != "":
		_atravessar(saida)
		# co-op: a névoa segura você no vão até o grupo chegar (nada de vazio)
		if coop and not _transicao:
			var porta := sala.pos_porta(saida)
			var n := sala._normal_porta(saida)
			var alem := (jogador.position - porta).dot(n)
			if alem > 0.22:
				jogador.position -= n * (alem - 0.22)


## Ponto do chão (y = 0) embaixo do mouse.
func _ponto_mouse() -> Vector3:
	var tela := get_viewport().get_mouse_position()
	var origem := _camera.project_ray_origin(tela)
	var raio := _camera.project_ray_normal(tela)
	if absf(raio.y) < 0.001:
		return jogador.position
	var t := -origem.y / raio.y
	return origem + raio * t


## Vira para o mouse com velocidade máxima `vel_ang` (rad/s).
func _virar_para_mouse(delta: float, vel_ang: float) -> void:
	var para := _ponto_mouse() - jogador.position
	para.y = 0.0
	if para.length() > 0.2:
		_virar_para(para.normalized(), vel_ang, delta)


func _frente() -> Vector3:
	return Vector3(sin(jogador.rotation.y), 0, cos(jogador.rotation.y))


## Começo de golpe: vira na hora para o mouse ou, se houver um inimigo na
## direção do mouse, para ele e avança até ficar no alcance.
func _mirar_e_avancar(alcance: float, forca: float) -> void:
	var mira := _frente()
	if not _auto:
		var para := _ponto_mouse() - jogador.position
		para.y = 0.0
		if para.length() > 0.2:
			mira = para.normalized()
	var alvo: Dictionary = {}
	var melhor := INF
	for e in sala.inimigos:
		var rig: RigVoxel = e["rig"]
		var d := rig.position - jogador.position
		d.y = 0.0
		var dist := d.length()
		if dist < 0.01 or dist > alcance + RAIO_MIRA or not inimigo_visivel(e):
			continue
		var cosseno := mira.dot(d / dist)
		if cosseno < (0.35 if _auto else 0.9):
			continue
		var nota := dist * (2.0 - cosseno)
		if nota < melhor:
			melhor = nota
			alvo = e
	if not alvo.is_empty():
		var rig2: RigVoxel = alvo["rig"]
		var d2 := rig2.position - jogador.position
		d2.y = 0.0
		if _auto:
			mira = d2.normalized()
		var falta := maxf(0.0, d2.length() - alcance * 0.75)
		forca = minf(forca + falta * 4.0, 9.5)
	jogador.rotation.y = atan2(mira.x, mira.z)
	_impulso = mira * forca


## Já passou do impacto de um golpe leve? Então o próximo clique emenda na hora.
func _pode_encadear() -> bool:
	return _acao_t > 0.0 and _encadear_ok and _tempo >= _impacto_em + 0.13 and cambaleio <= 0.0 and _rolando <= 0.0 and _mergulho == 0


## O bot: vai até o inimigo mais perto e ataca; sem inimigos, segue para uma
## porta (de preferência para uma sala ainda não visitada).
func _entrada_bot() -> Vector2:
	var alvo := Vector3.INF
	var melhor := INF
	for e in sala.inimigos:
		var dist := (e["rig"] as RigVoxel).position.distance_to(jogador.position)
		if dist < melhor:
			melhor = dist
			alvo = (e["rig"] as RigVoxel).position
	if alvo != Vector3.INF:
		if not jogador.bolsa_na_mao and is_instance_valid(_bolsa_fora) and not _bolsa_voando and melhor > 2.0:
			alvo = _bolsa_fora.position
		elif melhor < 1.5:
			var para := alvo - jogador.position
			jogador.rotation.y = atan2(para.x, para.z)
			_ataque_bot()
			return Vector2.ZERO
	elif not _desejo_bot().is_empty():
		var desejo := _desejo_bot()
		alvo = desejo["pos"]
		if _dist_chao(alvo) < desejo["raio"]:
			(desejo["acao"] as Callable).call()
			_caminho.clear()
			return Vector2.ZERO
	elif sala.def["tipo"] == "escada":
		# guardião vencido: vai até o selo e desce
		var lado := "n" if not sala.tem_porta("n") else "o"
		alvo = sala.pos_porta(lado) - sala._normal_porta(lado) * 1.3
		if jogador.position.distance_to(alvo) < 0.6 and not _transicao:
			print("[bot] rompeu o selo, descendo ao andar ", _numero + 1, " | ", bolsa.descricao_golpe())
			_descer()
			return Vector2.ZERO
	else:
		if _alvo_porta == "" or not sala.tem_porta(_alvo_porta):
			var opcoes: Array = []
			for dir in Sala.DIRS:
				if sala.tem_porta(dir):
					opcoes.append(dir)
			opcoes.sort_custom(func(a, b): return int(andar["salas"][sala.def["portas"][a]]["visitada"]) < int(andar["salas"][sala.def["portas"][b]]["visitada"]))
			_alvo_porta = opcoes[0] if randf() < 0.8 else opcoes[randi() % opcoes.size()]
		alvo = sala.pos_porta(_alvo_porta) + sala._normal_porta(_alvo_porta) * 0.6
		# primeiro alinha com a porta, depois atravessa
		var na_frente := sala.pos_porta(_alvo_porta) - sala._normal_porta(_alvo_porta) * 1.2
		if jogador.position.distance_to(na_frente) > 0.5 and (jogador.position - sala.pos_porta(_alvo_porta)).dot(-sala._normal_porta(_alvo_porta)) > 0.9:
			alvo = na_frente
	var dir_mundo := (alvo - jogador.position)
	dir_mundo.y = 0.0
	# segue um caminho calculado na grade (recalcula a cada ~0.5 s)
	_recalc_caminho -= get_process_delta_time()
	if _recalc_caminho <= 0.0 or _caminho.is_empty():
		_recalc_caminho = 0.5
		_caminho = sala.caminho(jogador.position, alvo)
	while _caminho.size() > 1 and Vector2(_caminho[0].x - jogador.position.x, _caminho[0].z - jogador.position.z).length() < 0.3:
		_caminho.remove_at(0)
	var frente := dir_mundo.normalized()
	if not _caminho.is_empty():
		var prox := _caminho[0] - jogador.position
		prox.y = 0.0
		if prox.length() > 0.05:
			frente = prox.normalized()
	var d := frente.rotated(Vector3.UP, -YAW_CAMERA)
	return Vector2(d.x, d.z)


## O bot alterna os golpes para testar tudo: combo, carga, mergulho, arremesso.
var _bot_n := 0


func _ataque_bot() -> void:
	if _acao_t > 0.0 or _carregando or _altura > 0.0 or cambaleio > 0.0 or _rolando > 0.0:
		return
	_bot_n += 1
	if not jogador.bolsa_na_mao:
		_atacar()
	elif vida <= 4 and frascos > 0:
		print("[bot] bebe do frasco")
		_beber()
	elif not bolsa.cinto.is_empty() and _bot_n % 7 == 3:
		_usar_cinto(randi() % bolsa.cinto.size())
	elif _bot_n % 9 == 4:
		print("[bot] pulo + mergulho")
		_pular()
		get_tree().create_timer(0.25).timeout.connect(_atacar)
	elif _bot_n % 9 == 7:
		print("[bot] golpe carregado")
		_carregando = true
		jogador.carga = 0.5
		get_tree().create_timer(0.6).timeout.connect(func(): _soltar_forte(1.0))
	elif _bot_n % 7 == 5 and sala.inimigos.size() >= 2:
		_arremessar()
	else:
		_atacar()


var _bot_guarda_t := 0.0


## O bot apara (às vezes erra de propósito) e rola dos golpes de perigo.
func _defesa_bot() -> void:
	if _bot_guarda_t > 0.0:
		_bot_guarda_t -= get_process_delta_time()
		if _bot_guarda_t <= 0.0:
			_guarda_soltar()
		return
	for e in sala.inimigos:
		if e.get("fase", "") != "aviso" or e["t_fase"] > 0.16 or e["t_fase"] <= 0.0:
			continue
		var at: Dictionary = e["ataque"]
		if at["tipo"] in ["projetil", "area_alvo"]:
			continue
		if _dist_chao((e["rig"] as RigVoxel).position) > 4.5:
			continue
		if randf() < 0.25:
			return
		if e["perigo_vis"]:
			_esquivar()
		else:
			_guarda_apertar()
			_bot_guarda_t = 0.35
		return
	for p in ia.projeteis:
		var no: Node3D = p["no"]
		if not p["refletido"] and is_instance_valid(no) and _dist_chao(no.global_position) < 1.3:
			if p["perigo"]:
				_esquivar()
			elif randf() < 0.8:
				_guarda_apertar()
				_bot_guarda_t = 0.3
			return


func _alvo_arremesso_bot() -> Vector3:
	var melhor := Vector3.INF
	for e in sala.inimigos:
		var p := (e["rig"] as RigVoxel).position
		if melhor == Vector3.INF or p.distance_to(jogador.position) < melhor.distance_to(jogador.position):
			melhor = p
	return melhor if melhor != Vector3.INF else jogador.position + _frente() * 3.0


## O que o bot quer pegar/abrir nesta sala: {pos, raio, acao} ou vazio.
func _desejo_bot() -> Dictionary:
	if not jogador.bolsa_na_mao and is_instance_valid(_bolsa_fora) and not _bolsa_voando:
		return {"pos": _bolsa_fora.position, "raio": 0.5, "acao": _recolher_bolsa}
	for bau in sala.baus:
		return {"pos": bau["pos"], "raio": 1.2, "acao": _abrir_bau.bind(bau)}
	for corpo in sala.corpos_com_bolsa:
		return {"pos": corpo["pos"], "raio": 1.2, "acao": _revirar_corpo.bind(corpo)}
	for entrada in sala.itens_chao:
		var it: Dictionary = entrada["item"]
		if it.get("largado", false):
			continue
		var quer := false
		if Itens.categoria(it) == "consumivel":
			quer = bolsa.cinto.size() < Bolsa.CINTO or bolsa.cinto.any(func(c): return c["base"] == it["base"])
		elif Itens.categoria(it) == "gema":
			quer = not bolsa.estoque_cheio()
		elif Bolsa.vai_dentro(it):
			quer = not bolsa.cheia()
		else:
			var atual: Dictionary = bolsa.equipado[Itens.categoria(it)]
			quer = atual.is_empty() or Itens.poder(it) > Itens.poder(atual)
		if quer:
			return {"pos": entrada["pos"], "raio": 0.6, "acao": _pegar.bind(entrada)}
	return {}


func _posicionar_camera(delta: float) -> void:
	if _retrato != "":
		# câmera de teste: perto do explorador ("frente", "costas" ou "lado")
		var ang: float = jogador.rotation.y + {"frente": 0.0, "costas": PI, "lado": PI * 0.5}.get(_retrato, 0.0)
		var centro := jogador.position + Vector3(0, 1.0, 0)
		_camera.position = centro + Vector3(sin(ang) * 5.5, 1.8, cos(ang) * 5.5)
		_camera.look_at(centro)
		return
	var off := Vector3(sin(YAW_CAMERA) * cos(PITCH_CAMERA), -sin(PITCH_CAMERA), cos(YAW_CAMERA) * cos(PITCH_CAMERA)) * _dist_camera
	# Enquadra a sala inteira (estilo diorama), puxando um pouco para o jogador.
	# salas pequenas: diorama inteiro; salas grandes: a câmera segue você
	var maior := maxf(sala.w, sala.d)
	_zoom = lerpf(_zoom, _zoom_alvo, minf(1.0, delta * 8.0))
	_dist_camera = (8.0 + minf(maior, 7.0) * 1.6) * _zoom
	var seguir := 0.45 if maior <= 6.0 else 0.92
	# com zoom perto a câmera gruda no explorador
	seguir = lerpf(seguir, 1.0, clampf((1.0 - _zoom) * 2.5, 0.0, 1.0))
	var alvo := Vector3.ZERO.lerp(jogador.position, seguir) + Vector3(0, 0.4, 0)
	_folga_camera = _folga_camera.lerp(Vector3(_vel.x, 0, _vel.z) * 0.16 * seguir, minf(1.0, delta * 3.0))
	var desejada := alvo + _folga_camera + off
	_camera.position = _camera.position.lerp(desejada, minf(1.0, delta * 6.0))
	_tremor = maxf(0.0, _tremor - delta * 2.5)
	if _efeitos and _tremor > 0.5:
		_efeitos.tranco = maxf(_efeitos.tranco, (_tremor - 0.5) * 0.8)
	if _tremor > 0.0:
		_camera.position += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * _tremor * 0.15
	_camera.look_at(_camera.position - off)


# --- Combate ------------------------------------------------------------------

## Clique: próximo golpe do combo (lado, revés, giro). Cada golpe compromete:
## não dá para andar nem virar depois do impacto. No ar vira mergulho; sem a
## bolsa, soco ou a arma do bolso. Perto de alguém vulnerável: golpe fatal.
func _atacar() -> void:
	if _morto or _transicao or _inv_aberto or _loja_aberta:
		return
	if _pode_encadear():
		_cancelar_acao()
	if _acao_t > 0.0 or cambaleio > 0.0 or _rolando > 0.0:
		_guardar_buffer("golpe")
		return
	if _altura > 0.05:
		_mergulhar()
		return
	var alvo := _alvo_fatal()
	if not alvo.is_empty():
		_golpe_fatal(alvo)
		return
	if _e_arco() and not _auto:
		return  # o arco é só puxar e soltar (segurar o clique)
	var custo := CUSTO_GOLPE
	if _usando_arma():
		var ga := _golpe_da_arma()
		custo = CUSTO_PESADO if ga.get("pesado", false) else (CUSTO_GOLPE * 0.7 if ga.has("tiro") else CUSTO_GOLPE)
	if not _gastar_folego(custo):
		return
	if _usando_arma():
		_golpe_arma()
		return
	if not jogador.bolsa_na_mao:
		_golpe_sem_bolsa()
		return
	if _tempo - _fim_ultimo_golpe > 0.7:
		_combo = 0
	var g: Dictionary = COMBO[_combo % COMBO.size()]
	_mirar_e_avancar(g["alcance"] + bolsa.stat("alcance"), 3.0 if not g["area"] else 1.5)
	_encadear_ok = not g["area"]
	_combo = (_combo + 1) % COMBO.size()
	var vel := maxf(0.5, 1.0 + bolsa.stat("ataque"))
	jogador.velocidade = vel
	var impacto: float = g["impacto"] / vel
	_acao_t = g["fim"] / vel
	_impacto_em = _tempo + impacto
	_fim_ultimo_golpe = _tempo + _acao_t
	ataque_id += 1
	ruido = maxf(ruido, 5.0)
	_vel *= 0.6
	jogador.tocar(g["estado"])
	get_tree().create_timer(impacto * 0.55, false).timeout.connect(func():
		if jogador.acao_atual() == g["estado"]:
			Som.tocar("golpe", jogador.position, -3.0, 0.85 if g["area"] else 1.0))
	await get_tree().create_timer(impacto, false).timeout
	if _morto or not jogador.bolsa_na_mao or jogador.acao_atual() != g["estado"]:
		return
	var alcance: float = g["alcance"] + bolsa.stat("alcance")
	if g["area"]:
		_aplicar_golpe(true, jogador.position, alcance, g["mult"], 1.1)
	else:
		_aplicar_golpe(false, jogador.position + _frente() * 1.1, alcance, g["mult"], 1.0)


func _arma() -> Dictionary:
	return bolsa.equipado["bolso"]


## Lutando com a arma da mão? (também quando a bolsa foi arremessada)
func _usando_arma() -> bool:
	return not _arma().is_empty() and (arma_ativa or not jogador.bolsa_na_mao)


func _escudo() -> Dictionary:
	return bolsa.equipado.get("escudo", {})


## O escudo só vale com uma mão livre: nada de arco, besta ou arma de duas mãos.
func _escudo_ativo() -> bool:
	if _escudo().is_empty() or ideias.escudo_fora:
		return false
	if _usando_arma():
		return not _duas_maos() and _arma().get("base", "") not in ["arco", "besta"]
	return true


func _escudo_stat(nome: String) -> float:
	return _escudo()["stats"].get(nome, 0.0) if _escudo_ativo() else 0.0


## Inclina o escudo: pendurado no braço ou erguido de frente na guarda.
func _orientar_escudo() -> void:
	if not _escudo_no_braco or not is_instance_valid(_malha_escudo):
		return
	var k: float = jogador._suave_guarda
	var repouso := Basis(Vector3.UP, PI * 0.5)
	var pai := _malha_escudo.get_parent() as Node3D
	var guarda := (pai.global_basis.orthonormalized().inverse() * jogador.global_basis.orthonormalized())
	_malha_escudo.basis = Basis(repouso.get_rotation_quaternion().slerp(guarda.get_rotation_quaternion(), k))
	_malha_escudo.position = ESCUDO_REPOUSO.lerp(ESCUDO_REPOUSO + Vector3(-0.05, 0.08, 0.12), k)


func _duas_maos() -> bool:
	if not _usando_arma():
		return false
	var a := _arma()
	return Itens.BASES.get(a.get("base", ""), {}).get("duas_maos", false)


## Cria um inimigo no meio da luta (chefe chamando ajuda, reforços, mímico).
func invocar(nome: String, perto: Vector3, alerta := true) -> Dictionary:
	if coop and coop.cliente():
		return coop.pedir_invocar(nome, perto)
	var rig := ModelosVoxel.rig(nome)
	var flutua := rig.locomocao == RigVoxel.Locomocao.FLUTUANTE
	var pos := perto
	for k in 16:
		var p := perto + Vector3(randf_range(-2.6, 2.6), 0, randf_range(-2.6, 2.6))
		if sala.pode_andar(p, 0.4, flutua) and _dist_chao(p) > 1.5:
			pos = p
			break
	rig.position = Vector3(pos.x, 0.2, pos.z)
	rig.rotation.y = atan2(jogador.position.x - pos.x, jogador.position.z - pos.z)
	sala.add_child(rig)
	var e := {"rig": rig, "indice": -2, "nome": nome, "hp": 1, "recarga": 1.2}
	sala.inimigos.append(e)
	ia.iniciar(e)
	if alerta:
		ia.alertar(e, false)
	_explosao(rig.position + Vector3(0, 0.8, 0), ["abismo"], 0.6)
	Som.tocar("teleporte", rig.position, -6.0, 1.2)
	return e


## Um goblin chegou à porta: some e volta com reforços se você ainda estiver aqui.
func inimigo_fugiu(e: Dictionary) -> void:
	var rig: RigVoxel = e["rig"]
	var porta: String = e["fugindo"]
	ia._cancelar(e)
	sala.inimigos.erase(e)
	if e["indice"] >= 0:
		sala.def["mortos"].append(e["indice"])
	var tw := rig.create_tween()
	tw.tween_property(rig, "scale", Vector3(0.1, 0.1, 0.1), 0.3)
	tw.tween_callback(rig.queue_free)
	_avisar_item("Ele fugiu... e vai voltar com mais")
	var sala_agora := sala
	var nome: String = e["nome"]
	get_tree().create_timer(7.0).timeout.connect(func():
		if sala != sala_agora or _morto:
			return
		var pos := sala.pos_entrada(porta)
		var pool: Array = sala.def["inimigos"] if not sala.def["inimigos"].is_empty() else [nome]
		for n in [nome, pool[randi() % pool.size()], pool[randi() % pool.size()]]:
			var r := invocar(n, pos)
			r["fuga_decidida"] = true
		Som.tocar("alerta", pos, 0.0, 0.8)
		_mostrar_titulo("", "Reforços chegam pela porta!"))


func _golpe_da_arma() -> Dictionary:
	return GOLPES_ARMA.get(_arma().get("base", "espada"), GOLPES_ARMA["espada"])


## Golpe com a arma da mão: cada tipo tem ritmo, alcance e forma próprios.
func _golpe_arma() -> void:
	var arma := _arma()
	var g := _golpe_da_arma()
	if _tempo - _fim_ultimo_golpe > 0.7:
		_combo = 0
	var pesada: bool = g.get("pesado", false)
	_encadear_ok = not pesada
	var estado: int
	if g.has("passos"):
		var passos: Array = g["passos"]
		var passo: Dictionary = passos[_combo % passos.size()]
		g = g.merged(passo, true)
		estado = passo["anim"]
		jogador.definir_golpe(_combo % passos.size())
		if _combo % passos.size() == passos.size() - 1:
			_encadear_ok = false  # finalizador: não emenda, recupera
	else:
		var anims: Array = g["anims"]
		estado = anims[_combo % anims.size()]
		jogador.definir_golpe(_combo % anims.size())
	if g.has("tiro"):
		_mirar_e_avancar(8.0, 0.0)
	else:
		_mirar_e_avancar(g.get("alcance", 1.9) + arma["stats"].get("alcance", 0.0), g.get("avanco", 1.5 if pesada else 3.0))
	_combo += 1
	var vel := maxf(0.5, 1.0 + bolsa.stat("ataque") + arma["stats"].get("ataque", 0.0))
	var impacto: float = g["impacto"] / vel
	_acao_t = g["fim"] / vel
	_impacto_em = _tempo + impacto
	_fim_ultimo_golpe = _tempo + _acao_t
	ataque_id += 1
	ruido = maxf(ruido, 2.5 if g.has("tiro") else 4.5)
	_vel *= 0.35 if pesada else 0.6
	jogador.velocidade = clampf(IMPACTO_ANIM.get(estado, impacto) / impacto, 0.6, 2.2)
	if g.get("tiro", "") == "virote":
		# a animação da besta inclui a recarga: dura o golpe inteiro
		jogador.velocidade = RigVoxel.DURACAO[estado] / _acao_t
	jogador.tocar(estado)
	if not g.has("tiro"):
		get_tree().create_timer(impacto * 0.6, false).timeout.connect(func():
			if jogador.acao_atual() == estado:
				Som.tocar("golpe_pesado" if g.get("pesado", false) else "golpe", jogador.position, -3.0, 1.0 if g.get("pesado", false) else 1.2))
	await get_tree().create_timer(impacto, false).timeout
	if _morto or jogador.acao_atual() != estado:
		return
	if g.has("tiro"):
		_disparar_jogador(g, 0.0)
		return
	if pesada:
		_impulso += _frente() * 2.2
	var alcance: float = g["alcance"] + arma["stats"].get("alcance", 0.0)
	var pesado: bool = g.get("pesado", false)
	if g.has("area"):
		var centro: Vector3 = jogador.position if g.get("giro", false) else jogador.position + _frente() * g["area"] * 0.9
		_marca_golpe(centro, _frente(), g["area"] + 0.2, -1.0, pesado)
		_aplicar_golpe(true, centro, g["area"] + 0.2, g["mult"], 1.0, g["postura"], pesado)
		if g.get("duas_maos", false):
			tremer(0.55)
			_poeira(centro, 1.3)
			Som.tocar("impacto_pesado", centro, 0.0, 0.8)
	else:
		_marca_golpe(jogador.position, _frente(), alcance, g["arco"], pesado)
		_aplicar_golpe(false, jogador.position + _frente() * alcance * 0.55, alcance, g["mult"], 0.8, g["postura"], pesado, g["arco"])


## Rastro do golpe no chão: mostra exatamente o alcance e o cone que acertou
## (lança = faixa longa e fina, machado = leque largo, martelo = círculo).
func _marca_golpe(origem: Vector3, frente: Vector3, alcance: float, arco: float, pesado: bool) -> void:
	var meio := acos(clampf(arco, -1.0, 1.0))
	var im := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var base := atan2(frente.x, frente.z)
	var passos := maxi(6, int(meio * 10.0))
	var cor := Color(1.0, 0.8, 0.5, 0.0)
	var cor_borda := Color(1.0, 0.78, 0.45, 0.55 if pesado else 0.4)
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, mat)
	for k in passos:
		var a0 := base - meio + 2.0 * meio * k / passos
		var a1 := base - meio + 2.0 * meio * (k + 1) / passos
		var p0 := Vector3(sin(a0), 0, cos(a0))
		var p1 := Vector3(sin(a1), 0, cos(a1))
		# faixa na borda do alcance (some para dentro)
		for t in [[0.78, cor, cor_borda]]:
			var r0: float = alcance * t[0]
			im.surface_set_color(t[1]); im.surface_add_vertex(p0 * r0)
			im.surface_set_color(t[2]); im.surface_add_vertex(p0 * alcance)
			im.surface_set_color(t[2]); im.surface_add_vertex(p1 * alcance)
			im.surface_set_color(t[1]); im.surface_add_vertex(p0 * r0)
			im.surface_set_color(t[2]); im.surface_add_vertex(p1 * alcance)
			im.surface_set_color(t[1]); im.surface_add_vertex(p1 * r0)
	im.surface_end()
	var mi := MeshInstance3D.new()
	mi.mesh = im
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sala.add_child(mi)
	mi.global_position = Vector3(origem.x, 0.09, origem.z)
	var tw := mi.create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.22).from(1.0)
	tw.tween_callback(mi.queue_free)


## Q: troca entre a arma da mão e a bolsa.
func _trocar_arma() -> void:
	if _morto or _transicao:
		return
	if _arma().is_empty():
		_avisar_item("Nenhuma arma na mão  ·  pegue uma ou use Q na bolsa (Tab)")
		return
	if not jogador.bolsa_na_mao:
		return
	if _acao_t > 0.0 or _carregando:
		return
	arma_ativa = not arma_ativa
	_combo = 0
	Som.tocar("equipar", jogador.position, -6.0)
	_avisar_item(("Arma: " + _arma()["nome"]) if arma_ativa else "Lutando com a bolsa")
	_atualizar_bolsa()


## Flecha (arco) ou orbe mágico (cajado) na direção do mouse.
func _disparar_jogador(g: Dictionary, carga: float, dir_forcada := Vector3.ZERO, mult_x := 1.0, vel_x := 1.0, perfura_x := false) -> void:
	var flecha: bool = g["tiro"] in ["flecha", "virote"]
	var virote: bool = g["tiro"] == "virote"
	var dir := _frente()
	if dir_forcada != Vector3.ZERO:
		dir = dir_forcada
	elif not _auto:
		var para := _ponto_mouse() - jogador.position
		para.y = 0.0
		if para.length() > 0.3:
			dir = para.normalized()
	var els := _elementos_atuais()
	var cor: Color = Bolsa.ELEMENTOS[els[0]]["cor"] if not els.is_empty() else (Color("#fff1c8") if flecha else Color("#b98cff"))
	var no := Node3D.new()
	var corpo := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	if flecha:
		var haste := BoxMesh.new()
		haste.size = Vector3(0.06, 0.06, 0.5) if virote else Vector3(0.04, 0.04, 0.62)
		mat.albedo_color = Color("#8a6a48")
		haste.material = mat
		corpo.mesh = haste
		var ponta := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.08, 0.08, 0.12)
		var mp := StandardMaterial3D.new()
		mp.albedo_color = cor
		mp.emission_enabled = true
		mp.emission = cor
		mp.emission_energy_multiplier = 4.0 if not els.is_empty() else 1.0
		pm.material = mp
		ponta.mesh = pm
		ponta.position = Vector3(0, 0, 0.34)
		no.add_child(ponta)
	else:
		var esfera := SphereMesh.new()
		esfera.radius = 0.16 + 0.08 * carga
		esfera.height = esfera.radius * 2.0
		mat.albedo_color = cor
		mat.emission_enabled = true
		mat.emission = cor
		mat.emission_energy_multiplier = 6.0
		esfera.material = mat
		corpo.mesh = esfera
		var luz := OmniLight3D.new()
		luz.light_color = cor
		luz.light_energy = 2.0
		luz.omni_range = 2.5
		no.add_child(luz)
	no.add_child(corpo)
	if not els.is_empty() or not flecha:
		var rastro := _fx(els[0] if not els.is_empty() else "abismo", "aura")
		rastro.amount = 16
		rastro.emission_sphere_radius = 0.06
		no.add_child(rastro)
	sala.add_child(no)
	no.global_position = jogador.position + Vector3(0, 1.05, 0) + dir * 0.45
	no.rotation.y = atan2(dir.x, dir.z)
	var mult: float = (g["mult"] + 1.6 * carga) * mult_x
	_tiros.append({
		"no": no, "vel": dir * (g["vel"] + 9.0 * carga) * vel_x, "vida": 1.6, "flecha": flecha,
		"dano": maxi(1, roundi(_dano_base() * mult * (_mult_dano() + _passiva("tiro_pct")))), "postura": g["postura"] * (1.0 + 1.5 * carga),
		"perfura": virote or perfura_x or carga >= 1.0 or _passiva("perfura") > 0.0, "atingidos": [],
	})
	if flecha:
		Som.tocar("arco_soltar", jogador.position, -2.0, 0.8 if virote else 1.0)
	else:
		Som.tocar("projetil_lanca", jogador.position, -4.0, 1.2)


func _atualizar_tiros(delta: float) -> void:
	for t in _tiros.duplicate():
		var no: Node3D = t["no"]
		if not is_instance_valid(no):
			_tiros.erase(t)
			continue
		t["vida"] -= delta
		t["vel"] = ideias.curvar(t["vel"], no.global_position, true, delta)
		var vel: Vector3 = t["vel"]
		var pos := no.global_position + vel * delta
		no.global_position = pos
		var chao := Vector3(pos.x, 0, pos.z)
		# flechas voam por cima dos obstáculos baixos
		if t["vida"] <= 0.0 or not sala.pode_andar(chao, 0.05, true, true):
			_poeira(chao, 0.4)
			Som.tocar("projetil_impacto", chao, -12.0, 1.4)
			no.queue_free()
			_tiros.erase(t)
			continue
		for e in sala.inimigos.duplicate():
			if e in t["atingidos"]:
				continue
			var rig: RigVoxel = e["rig"]
			if Vector2(rig.position.x - pos.x, rig.position.z - pos.z).length() < 0.6:
				t["atingidos"].append(e)
				if _ferir(e, vel.normalized(), t["dano"], true, t["postura"], false):
					Som.tocar("flecha_crava" if t.get("flecha", false) else "impacto", pos, -2.0, 1.0)
				var els := _elementos_atuais()
				if not els.is_empty():
					_explosao(pos, els, 0.5)
				if not t["perfura"]:
					no.queue_free()
					_tiros.erase(t)
					break


## Sem a bolsa: corte com a arma do bolso ou soco.
func _golpe_sem_bolsa() -> void:
	var arma: Dictionary = bolsa.equipado["bolso"]
	var vel := maxf(0.5, 1.0 + bolsa.stat("ataque") + arma.get("stats", {}).get("ataque", 0.0))
	var com_arma := not arma.is_empty()
	var estado := E.CORTE if com_arma else E.SOCO
	_mirar_e_avancar(1.8 if com_arma else 1.4, 3.0)
	_encadear_ok = true
	_acao_t = (0.52 if com_arma else 0.4) / vel
	var impacto := (0.2 if com_arma else 0.14) / vel
	_impacto_em = _tempo + impacto
	ataque_id += 1
	ruido = maxf(ruido, 4.0)
	_vel *= 0.6
	jogador.tocar(estado)
	Som.tocar("golpe", jogador.position, -6.0, 1.25)
	await get_tree().create_timer(impacto, false).timeout
	if _morto or jogador.acao_atual() != estado:
		return
	var alcance: float = (1.8 + arma.get("stats", {}).get("alcance", 0.0)) if com_arma else 1.4
	_aplicar_golpe(false, jogador.position + _frente() * 0.9, alcance, 1.0 if com_arma else 0.6, 0.5, 0.7)


## Segurando o clique: depois de um instante começa a carregar o golpe forte.
func _segurar_clique(delta: float) -> void:
	if _clique_t < 0.0:
		return
	_clique_t += delta
	if _e_arco() and not _auto:
		_puxar_arco(delta)
		return
	if not _carregando and _clique_t >= TEMPO_SEGURAR and folego > 0.5 and (jogador.bolsa_na_mao or _usando_arma()) and _altura <= 0.0 and _acao_t <= 0.0 and _rolando <= 0.0 and cambaleio <= 0.0:
		_carregando = true
		_carga_cheia = false
		_buffer = ""
		Som.tocar("carga", jogador.position, -6.0, 1.0, 0.0)
	if _carregando:
		jogador.carga = clampf((_clique_t - TEMPO_SEGURAR) / 1.1, 0.01, 1.0)
		_brilho_golpe = maxf(_brilho_golpe, jogador.carga * 0.8)
		if jogador.carga >= 1.0:
			_tremor = maxf(_tremor, 0.12)
			if not _carga_cheia:
				_carga_cheia = true
				Som.tocar("carga_max", jogador.position, -4.0, 1.0, 0.0)


func _soltar_clique() -> void:
	if _clique_t < 0.0:
		return
	var t := _clique_t
	_clique_t = -1.0
	if puxando:
		_soltar_arco()
		return
	if _carregando:
		_soltar_forte(jogador.carga)
	elif t < TEMPO_SEGURAR + 0.3:
		_atacar()


## Golpe forte: lento, mas quebra postura; quanto mais carregado, mais forte.
func _soltar_forte(carga: float) -> void:
	_carregando = false
	jogador.carga = 0.0
	if _morto or cambaleio > 0.0:
		return
	if not _gastar_folego(CUSTO_FORTE):
		return
	if _usando_arma():
		_forte_arma(carga)
		return
	if not jogador.bolsa_na_mao:
		return
	_mirar_e_avancar(1.8 + carga * 0.9, 2.0 + 3.0 * carga)
	_encadear_ok = false
	_acao_t = 0.9
	var impacto := 0.19
	_impacto_em = _tempo + impacto
	ataque_id += 1
	ruido = maxf(ruido, 6.0)
	jogador.tocar(E.FORTE)
	Som.tocar("golpe_pesado", jogador.position, -2.0)
	await get_tree().create_timer(impacto, false).timeout
	if _morto or jogador.acao_atual() != E.FORTE:
		return
	_bonus_elem = 1 if carga >= 1.0 else 0
	var centro := jogador.position + _frente() * 1.3
	_aplicar_golpe(true, centro, 1.6 + carga * 0.9 + bolsa.stat("alcance"), 1.6 + 1.6 * carga, 1.0 + carga, 1.6 + 1.4 * carga, true)
	_bonus_elem = 0
	_tremor = 0.6 + carga * 0.6
	if carga >= 1.0:
		_avisar_item("GOLPE MÁXIMO!")


## Golpe forte com a arma da mão (ou disparo carregado do arco/cajado).
func _forte_arma(carga: float) -> void:
	var g := _golpe_da_arma()
	_encadear_ok = false
	if g.has("tiro"):
		_mirar_e_avancar(8.0, 0.0)
	else:
		_mirar_e_avancar(g.get("alcance", 1.9), 2.0 + 3.0 * carga)
	ataque_id += 1
	jogador.velocidade = 1.0
	if g.has("tiro"):
		_acao_t = 0.45
		_impacto_em = _tempo
		jogador.tocar(E.DISPARO)
		_disparar_jogador(g, carga)
		if carga >= 1.0:
			_avisar_item("TIRO MÁXIMO!")
		return
	_acao_t = 0.95
	var impacto := 0.19
	_impacto_em = _tempo + impacto
	ruido = maxf(ruido, 6.0)
	jogador.tocar(E.FORTE)
	Som.tocar("golpe_pesado", jogador.position, -2.0)
	await get_tree().create_timer(impacto, false).timeout
	if _morto or jogador.acao_atual() != E.FORTE:
		return
	var arma := _arma()
	var alcance: float = g.get("alcance", 1.9) + arma["stats"].get("alcance", 0.0) + 0.3 * carga
	var centro := jogador.position + _frente() * alcance * 0.6
	_aplicar_golpe(true, centro, alcance * 0.6 + 0.4 * carga, (1.5 + 1.4 * carga) * g["mult"], 1.0 + carga, (1.6 + 1.4 * carga) * g["postura"], true)
	_tremor = 0.5 + carga * 0.6
	if carga >= 1.0:
		_avisar_item("GOLPE MÁXIMO!")


## Guarda uma ação apertada no meio de outra (executa quando ficar livre).
func _guardar_buffer(acao: String) -> void:
	_buffer = acao
	_buffer_t = 0.35


func _executar_buffer() -> void:
	if _buffer == "" or _buffer_t <= 0.0:
		_buffer = ""
		return
	if _acao_t > 0.0 or cambaleio > 0.0 or _rolando > 0.0:
		return
	var acao := _buffer
	_buffer = ""
	match acao:
		"golpe": _atacar()
		"rolar": _esquivar()
		"guarda":
			if _guardando:
				_guarda_apertar()


func _cancelar_acao() -> void:
	_parar_arco()
	_impulso = Vector3.ZERO
	jogador.parar_acao()
	jogador.velocidade = 1.0
	_acao_t = 0.0
	_impacto_em = -10.0
	_carregando = false
	jogador.carga = 0.0


# --- Guarda, aparar e golpe fatal -------------------------------------------------

func _pode_guardar() -> bool:
	return _rolando <= 0.0 and cambaleio <= 0.0 and _acao_t <= 0.0 and not _bebendo and _altura <= 0.0


## Clique direito: ergue a guarda. Apertar no instante do golpe = aparar.
func _guarda_apertar() -> void:
	if _morto or _transicao or _inv_aberto or _loja_aberta:
		return
	_guardando = true
	if _rolando > 0.0 or cambaleio > 0.0 or _bebendo or _altura > 0.0:
		return
	if _acao_t > 0.0:
		# dá para cancelar o preparo do golpe (antes do impacto) ou o fim dele
		if _tempo < _impacto_em or _acao_t < 0.22 or (_encadear_ok and _tempo >= _impacto_em + 0.1):
			_cancelar_acao()
		else:
			_guardar_buffer("guarda")
			return
	_carregando = false
	jogador.carga = 0.0
	_clique_t = -1.0
	var spam := _tempo - _ultimo_aperto_guarda < 0.45
	_ultimo_aperto_guarda = _tempo
	_aparar_t = _tempo
	_janela = ((JANELA_APARAR_SPAM if spam else JANELA_APARAR) + _passiva("aparar")) * (1.0 + minf(1.0, _escudo_stat("aparo")))
	Som.tocar("guarda", jogador.position, -12.0)


func _guarda_soltar() -> void:
	_guardando = false


## Um golpe inimigo chegou. Devolve "aparado", "bloqueado", "esquivou" ou "acertou".
## g = {dano, perigo, origem, dono, tipo, elemento, lento}
func receber_golpe(g: Dictionary) -> String:
	if _morto or _transicao:
		return "esquivou"
	# rolando: invulnerável do começo ao fim (dá para atravessar fogo e espinhos ativos)
	if _invulneravel > 0.0 or _rolando > 0.0:
		return "esquivou"
	var para: Vector3 = g["origem"] - jogador.position
	para.y = 0.0
	var dir := para.normalized() if para.length() > 0.05 else _frente()
	var escudo := _escudo_ativo()
	# com escudo a guarda cobre quase meia volta
	var de_frente := _frente().dot(dir) > (-0.15 if escudo else 0.1)
	var ponto := jogador.position + dir * 0.55 + Vector3(0, 0.9, 0)
	var bloqueio := minf(0.85, _escudo_stat("bloqueio"))
	if g["perigo"] and escudo and _guardando and de_frente and _pode_guardar() \
			and Itens.BASES[_escudo()["base"]].get("bloqueia_perigo", false):
		# o pavês segura até golpe vermelho: metade do dano passa
		var meio := maxi(1, ceili(g["dano"] * 0.5))
		vida = maxi(1, vida - meio)
		flutuante(jogador.position + Vector3(0, 2.0, 0), str(meio), Color("#ff8a6a"))
		postura += g["dano"] * 12.0 * (1.0 - bloqueio)
		_t_postura = 0.0
		Som.tocar("bloqueio", ponto, 0.0, 0.7)
		_faiscas(ponto, 1.0)
		_andar(-dir * 0.4)
		_tremor = maxf(_tremor, 0.45)
		_atualizar_vida()
		if postura >= 100.0:
			_quebrar_guarda()
		return "bloqueado"
	if not g["perigo"] and de_frente and _pode_guardar() and (_guardando or _tempo - _aparar_t <= _janela):
		if _tempo - _aparar_t <= _janela:
			postura = minf(100.0, postura + 3.0)
			_t_postura = 0.0
			jogador.tocar(E.APARAR)
			Som.tocar("aparar", ponto, 0.0)
			_faiscas(ponto, 1.4)
			_hitstop(0.09)
			_tremor = maxf(_tremor, 0.35)
			_dica("aparar_ok", "Aparou! Cada golpe aparado enche a postura do inimigo. Encha tudo e golpeie: golpe fatal.")
			if coop and coop.host() and g.get("dono") is Dictionary:
				coop.registrar_aparo(g["dono"], coop.meu_id())
			return "aparado"
		postura += g["dano"] * 12.0 * (1.0 + _passiva("bloqueio_custo")) * (1.0 - bloqueio)
		_t_postura = 0.0
		Som.tocar("bloqueio", ponto, -2.0, 0.8 if escudo else 1.0)
		_faiscas(ponto, 0.6)
		_andar(-dir * (0.12 if escudo else 0.25))
		_tremor = maxf(_tremor, 0.25)
		if postura >= 100.0:
			_quebrar_guarda()
		else:
			_dica("aparar", "Bloquear gasta postura. Aperte o clique direito NO INSTANTE do golpe para aparar.")
		return "bloqueado"
	_sofrer_dano(g, dir)
	return "acertou"


## Dinâmica do bioma na sala: esporos drenam fôlego, água rasa deixa lento,
## holofote acorda a sala inteira, goteira derruba estalactites.
func _processar_zonas(delta: float) -> void:
	_na_agua = false
	if sala == null or sala.zonas.is_empty():
		return
	_alarme_cd -= delta
	_goteira_cd -= delta
	var pj := Vector2(jogador.position.x, jogador.position.z)
	for z in sala.zonas:
		var pz := Vector2(z["pos"].x, z["pos"].z)
		match z["tipo"]:
			"esporos":
				if pj.distance_to(pz) < z["raio"]:
					folego = maxf(0.0, folego - 26.0 * delta)
					_folego_espera = maxf(_folego_espera, 0.4)
					vinheta = maxf(vinheta, 0.25)
					_dica("esporos", "Esporos roubam o fôlego. Saia da nuvem antes de lutar.")
			"rasa":
				if pj.distance_to(pz) < z["raio"]:
					_na_agua = true
			"holofote":
				var luz := sala.ponto_holofote(z)
				if _alarme_cd <= 0.0 and pj.distance_to(Vector2(luz.x, luz.z)) < z["raio"] and not sala.inimigos.is_empty():
					_alarme_cd = 6.0
					Som.tocar("perigo", jogador.position, 2.0, 0.7)
					_avisar_item("Alarme! O holofote te achou")
					for e in sala.inimigos:
						ia.alertar(e, false)
			"goteira":
				if _goteira_cd <= 0.0 and pj.distance_to(pz) < 4.5:
					_goteira_cd = randf_range(4.0, 7.0)
					_estalactite(Vector3(jogador.position.x, 0, jogador.position.z).lerp(z["pos"], 0.35))


## Estalactite que despenca: sombra no chão, depois o gelo.
func _estalactite(onde: Vector3) -> void:
	var raio := 1.0
	var marca: Node3D = ia._marca_chao(onde, raio, 1.0, true)
	get_tree().create_timer(1.0).timeout.connect(func():
		if is_instance_valid(marca):
			marca.queue_free()
		if sala == null or _morto:
			return
		_explosao(onde + Vector3(0, 0.4, 0), ["gelo"], 0.8)
		Som.tocar("nova_gelo", onde, -2.0)
		if Vector2(jogador.position.x - onde.x, jogador.position.z - onde.z).length() < raio and _altura <= 0.05:
			receber_golpe({"dano": 2 + _numero / 2, "perigo": true, "origem": onde, "dono": {"titulo": "uma estalactite"},
				"tipo": "area_alvo", "elemento": "gelo", "lento": 1.0})
		for e in sala.inimigos.duplicate():
			var r: RigVoxel = e["rig"]
			if Vector2(r.position.x - onde.x, r.position.z - onde.z).length() < raio:
				e["hp"] = maxi(1, e["hp"] - 3))


## Efeitos extras de golpes inimigos (ondas, ganchos, feixes, esporos).
func _aplicar_efeitos(g: Dictionary) -> void:
	var ef: Dictionary = g.get("efeitos", {})
	if ef.is_empty():
		return
	var origem: Vector3 = g.get("origem", jogador.position)
	var dir := Vector3(jogador.position.x - origem.x, 0, jogador.position.z - origem.z).normalized()
	var deslocar := 0.0
	if ef.has("empurra"):
		deslocar = ef["empurra"]
	if ef.has("puxa"):
		deslocar = -minf(ef["puxa"], maxf(0.0, Vector2(jogador.position.x - origem.x, jogador.position.z - origem.z).length() - 1.1))
	if absf(deslocar) > 0.01 and dir != Vector3.ZERO:
		var total := dir * deslocar
		var feito := [Vector3.ZERO]
		var tw := create_tween()
		tw.tween_method(func(k: float):
			var alvo := total * k
			_andar(alvo - feito[0])
			feito[0] = alvo, 0.0, 1.0, 0.22).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	if ef.has("marca"):
		_marcado_ate = _tempo + float(ef["marca"])
		_avisar_item("Marcado: você recebe mais dano")
	if ef.has("folego"):
		folego = maxf(0.0, folego - float(ef["folego"]))
		_folego_espera = maxf(_folego_espera, 1.0)


func _sofrer_dano(g: Dictionary, dir: Vector3) -> void:
	_levantar()
	var defesa := bolsa.stat("defesa")
	var dano := maxi(1, roundi(g["dano"] * (1.0 - minf(0.5, 0.06 * defesa)) * (1.25 if _maldito else 1.0) * (0.5 if _buffs.has("ferro") else 1.0)
		* (1.5 if _tempo < _marcado_ate else 1.0) * ideias.mult_recebido()))
	vida = maxi(0, vida - dano)
	_aplicar_efeitos(g)
	postura = minf(99.0, postura + dano * 4.0)
	_t_postura = 0.0
	_invulneravel = 0.45
	vinheta = 0.9
	_tremor = maxf(_tremor, 0.6 + 0.1 * dano)
	_hitstop(0.06)
	Som.tocar("jogador_dano", jogador.position, 0.0)
	if g.get("elemento", "") in Bolsa.ELEMENTOS:
		_explosao(jogador.position + Vector3(0, 0.8, 0), [g["elemento"]], 0.6)
	if g.get("lento", 0.0) > 0.0:
		_lento_gelo = g["lento"]
	var dono: Dictionary = g.get("dono", {})
	_ultima_causa = String(dono.get("titulo", dono.get("nome", "o frio")))
	if _auto:
		print("[bot] levou %d de dano de %s (vida %d)" % [dano, g["dono"].get("nome", "?"), vida])
	if g.get("perigo", false):
		_dica("perigo", "O losango vermelho é um golpe que não dá para aparar. Role com [Shift] ou saia da área.")
	if vida == 0:
		var amuleto := _item_com_poder("segunda_chance")
		if not amuleto.is_empty():
			amuleto["poder"] = ""
			amuleto["nome"] += " (gasto)"
			vida = maxi(1, _vida_max() / 2)
			_explosao(jogador.position + Vector3(0, 0.8, 0), ["abismo", "fogo"], 1.5)
			_mostrar_titulo("A morte foi recusada", "O medalhão se apaga. Não vai acontecer de novo.")
			return
		_morrer()
		return
	if vida <= _vida_max() / 3 and frascos > 0:
		_dica("frasco", "Pouca vida: [R] bebe do frasco. Beber deixa você aberto; afaste-se antes.")
	_cancelar_acao()
	_bebendo = false
	_guardando = _guardando and not _auto
	jogador.tocar(E.DANO)
	_acao_t = 0.45 if dano < 4 else 0.8
	_impacto_em = -10.0
	_vel = Vector3.ZERO
	_andar(-dir * (0.35 if dano < 4 else 0.7))


func _quebrar_guarda() -> void:
	postura = 100.0
	cambaleio = 1.3
	_guardando = false
	_cancelar_acao()
	jogador.tocar(E.RECUO)
	Som.tocar("postura_quebrada", jogador.position, 0.0)
	_tremor = maxf(_tremor, 0.8)
	_avisar_item("Guarda quebrada!")


## O inimigo aparou o golpe do jogador: tropeço curto.
func _recuar_aparado() -> void:
	_cancelar_acao()
	postura = minf(99.0, postura + 18.0)
	_t_postura = 0.0
	jogador.tocar(E.RECUO)
	_acao_t = 0.6
	_tremor = maxf(_tremor, 0.4)


func ao_quebrar_postura(e: Dictionary) -> void:
	_avisar_item("POSTURA QUEBRADA  ·  golpeie: golpe fatal")
	_tremor = maxf(_tremor, 0.7)
	_hitstop(0.12)
	_explosao((e["rig"] as RigVoxel).position + Vector3(0, 1.0, 0), ["fogo"], 0.6)


func projetil_refletido_acertou(e: Dictionary, p: Dictionary) -> void:
	ia.alertar(e)
	ia.ganhar_postura(e, 35.0)
	Som.tocar("impacto", (e["rig"] as RigVoxel).position, -2.0)
	_dano_inimigo(e, int(p["dano"]) * 2)


## Inimigo vulnerável ao alcance (postura quebrada ou distraído).
func _alvo_fatal() -> Dictionary:
	var melhor: Dictionary = {}
	var menor := 2.2
	for e in sala.inimigos:
		if not e.has("perfil") or not ia.pode_fatal(e):
			continue
		var d := _dist_chao((e["rig"] as RigVoxel).position)
		if d < menor:
			menor = d
			melhor = e
	return melhor


func _golpe_fatal(e: Dictionary) -> void:
	var rig: RigVoxel = e["rig"]
	var furtivo := ia.furtivo(e)
	var para := rig.position - jogador.position
	para.y = 0.0
	if para.length() > 0.05:
		jogador.rotation.y = atan2(para.x, para.z)
	_acao_t = 1.0
	_impacto_em = _tempo + 0.2
	_invulneravel = 1.1
	ataque_id += 1
	ruido = maxf(ruido, 3.5)
	_vel = Vector3.ZERO
	rig.parar_acao()
	e["atordoado_t"] = maxf(e.get("atordoado_t", 0.0), 1.2)
	e["estado_ia"] = "combate"
	jogador.tocar(E.FORTE)
	Som.tocar("golpe_fatal", rig.position, 0.0, 1.0, 0.03)
	await get_tree().create_timer(0.2, false).timeout
	if not sala.inimigos.has(e):
		return
	_hitstop(0.2)
	_tremor = 1.2
	var els := _elementos_atuais()
	_explosao(rig.position + Vector3(0, 0.8, 0), els if not els.is_empty() else ["fogo"], 1.6)
	_faiscas(rig.position + Vector3(0, 1.0, 0), 2.0, Color(1.0, 0.15, 0.1))
	_avisar_item("GOLPE FURTIVO" if furtivo else "GOLPE FATAL")
	if coop and coop.cliente():
		coop.fatal_remoto(e)
		if _passiva("fatal_cura") > 0.0:
			_curar(int(_passiva("fatal_cura")))
		return
	var dano := ia.dano_fatal(e)
	e["hp"] -= dano
	if _auto:
		print("[bot] golpe %s em %s" % ["furtivo" if furtivo else "fatal", e["nome"]])
	if _passiva("fatal_cura") > 0.0:
		_curar(int(_passiva("fatal_cura")))
	if e["hp"] <= 0:
		_matar(e)
	else:
		ia.pos_fatal(e)


func _hitstop(t: float) -> void:
	if not _captura.is_empty():
		return
	Engine.time_scale = 0.06
	_hitstop_ate = maxi(_hitstop_ate, Time.get_ticks_msec() + int(t * 1000.0))
	get_tree().create_timer(t, true, false, true).timeout.connect(func():
		Engine.time_scale = 0.2 if Time.get_ticks_msec() < _lenta_ate else 1.0)


func tremer(forca: float) -> void:
	_tremor = maxf(_tremor, forca)


## Faíscas de metal (aparar, bloquear, golpe fatal).
func _faiscas(ponto: Vector3, forca: float, cor := Color(1.0, 0.8, 0.4)) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = int(18 * forca) + 6
	p.lifetime = 0.45
	var cubo := BoxMesh.new()
	cubo.size = Vector3(0.03, 0.03, 0.12)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(cor.r * 4.0, cor.g * 4.0, cor.b * 4.0)
	cubo.material = mat
	p.mesh = cubo
	p.particle_flag_align_y = true
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 3.0 * forca
	p.initial_velocity_max = 7.0 * forca
	p.gravity = Vector3(0, -9.0, 0)
	p.damping_min = 2.0
	p.damping_max = 5.0
	p.position = ponto
	sala.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)
	var luz := OmniLight3D.new()
	luz.light_color = cor
	luz.light_energy = 5.0 * forca
	luz.omni_range = 3.0
	luz.position = ponto
	sala.add_child(luz)
	var tw := luz.create_tween()
	tw.tween_property(luz, "light_energy", 0.0, 0.25)
	tw.tween_callback(luz.queue_free)


# --- Frasco, agachar e descanso --------------------------------------------------

## R: bebe do frasco (cura). Leva tempo e deixa o explorador aberto; se apanhar
## no meio, o gole se perde.
func _beber() -> void:
	if _morto or _transicao or _altura > 0.0 or _bebendo:
		return
	if ideias.sem_frascos():
		Som.tocar("frasco_vazio", null, -4.0)
		_avisar_item("O pacto secou os frascos neste andar")
		return
	if frascos <= 0:
		Som.tocar("frasco_vazio", null, -4.0)
		_avisar_item("Frascos vazios  ·  descanse numa fogueira")
		return
	if _acao_t > 0.0 or cambaleio > 0.0 or _rolando > 0.0:
		return
	if _duas_maos() and _tempo - _fim_ultimo_golpe < 0.9:
		_avisar_item("Arma de duas mãos: termine o combo antes de beber")
		Som.tocar("frasco_vazio", null, -8.0, 0.8)
		return
	frascos -= 1
	_bebendo = true
	_carregando = false
	jogador.carga = 0.0
	_acao_t = 1.0
	_impacto_em = -10.0
	jogador.tocar(E.BEBER)
	_na_mao(ModelosItens.frasco_cura(), 0.95)
	Som.tocar("cura", jogador.position, -2.0, 1.0, 0.02)
	await get_tree().create_timer(0.6, false).timeout
	if not _bebendo or _morto:
		return
	_curar(maxi(1, roundi((CURA_FRASCO + bolsa.stat("vida") * 0.3) * (1.0 + _passiva("cura_pct")))))
	await get_tree().create_timer(0.35, false).timeout
	_bebendo = false


## Mostra um objeto na mão esquerda por `tempo` s (frasco, tônico, bandagem).
func _na_mao(malha: Mesh, tempo: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = malha
	mi.rotation = Vector3(PI * 0.5, 0, 0)
	mi.scale = Vector3.ONE * 0.55
	mi.position = ModelosItens.MAO - mi.basis * Vector3(0, 0.12, 0)
	jogador.no_parte("braco_e").add_child(mi)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE * 0.55, 0.0)
	tw.tween_interval(maxf(0.0, tempo - 0.15))
	tw.tween_property(mi, "scale", Vector3.ONE * 0.05, 0.15)
	tw.tween_callback(mi.queue_free)


## O item pego voa até o explorador e encolhe (sensação de "guardou").
func _voar_item(item: Dictionary, origem: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = ModelosItens.malha(item)
	mi.scale = Vector3.ONE * ModelosItens.escala_chao(item)
	add_child(mi)
	mi.global_position = origem
	var alvo_no := jogador.no_parte("bolsa")
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_method(func(k: float):
		var alvo := (alvo_no.global_position if is_instance_valid(alvo_no) else jogador.position) + Vector3(0, 0.2, 0)
		mi.global_position = origem.lerp(alvo, k * k) + Vector3(0, sin(k * PI) * 0.5, 0)
		mi.rotation.y = k * 6.0, 0.0, 1.0, 0.28)
	tw.tween_property(mi, "scale", Vector3.ONE * 0.15, 0.28).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(func():
		mi.queue_free()
		jogador.definir_aura(Color(1, 0.9, 0.6, 1.2), ["tronco", "bolsa"])
		get_tree().create_timer(0.12).timeout.connect(func():
			jogador.definir_aura(Color(0, 0, 0, 0), ["tronco"])
			_atualizar_bolsa()))


# --- Barra de atalhos (1..6) -------------------------------------------------------

## Tecla 1..6: usa o consumível, empunha a arma ou equipa o escudo do atalho.
func _usar_atalho(i: int) -> void:
	bolsa.arrumar_atalhos()
	var it: Dictionary = bolsa.atalhos[i]
	if it.is_empty():
		_avisar_item("Atalho [%d] vazio  ·  no inventário (Tab), passe o mouse num item e aperte %d" % [i + 1, i + 1])
		Som.ui("nao")
		return
	match Itens.categoria(it):
		"consumivel":
			for k in bolsa.cinto.size():
				if is_same(bolsa.cinto[k], it):
					_usar_cinto(k)
					return
		"arma":
			_empunhar(it)
		"escudo":
			_empunhar_escudo(it)


## Põe a arma do atalho na mão; a que estava na mão vai para o lugar dela.
func _empunhar(it: Dictionary) -> void:
	if _morto or _transicao or _loja_aberta or _acao_t > 0.0 or _carregando:
		return
	if is_same(bolsa.equipado["bolso"], it):
		if not _usando_arma():
			_trocar_arma()
		return
	var antiga: Dictionary = bolsa.equipado["bolso"]
	if not _trocar_de_lugar(it, antiga):
		return
	bolsa.equipado["bolso"] = it
	arma_ativa = true
	_combo = 0
	Som.tocar("equipar", jogador.position, -3.0)
	_avisar_item("Na mão: %s" % it["nome"])
	_atualizar_bolsa()
	if _inv_aberto:
		_desenhar_inventario()


func _empunhar_escudo(it: Dictionary) -> void:
	if _morto or _transicao or _loja_aberta or _acao_t > 0.0:
		return
	if is_same(bolsa.equipado["escudo"], it):
		_avisar_item("%s já está no braço" % it["nome"])
		return
	if not _trocar_de_lugar(it, bolsa.equipado["escudo"]):
		return
	bolsa.equipado["escudo"] = it
	Som.tocar("equipar", jogador.position, -3.0)
	_avisar_item("No braço: %s" % it["nome"])
	_atualizar_bolsa()
	if _inv_aberto:
		_desenhar_inventario()


## Tira `it` da bolsa/mochila e põe `antigo` no lugar (se houver). false = não achou.
func _trocar_de_lugar(it: Dictionary, antigo: Dictionary) -> bool:
	for lista: Array in [bolsa.itens, bolsa.estoque]:
		for k in lista.size():
			if is_same(lista[k], it):
				if antigo.is_empty():
					lista.remove_at(k)
				else:
					lista[k] = antigo
				return true
	return false


## Número no inventário: põe o item escolhido naquele atalho.
func _atalho_selecionado(i: int) -> void:
	var it := _painel.item_selecionado()
	if it.is_empty():
		return
	if not Bolsa.cabe_no_atalho(it):
		_avisar_item("Só consumíveis, armas e escudos vão nos atalhos")
		Som.ui("nao")
		return
	var tinha := is_same(bolsa.atalhos[i], it)
	bolsa.definir_atalho(i, it)
	_avisar_item(("%s saiu do atalho [%d]" if tinha else "%s no atalho [%d]") % [it["nome"], i + 1])
	Som.ui("mover")
	_desenhar_inventario()


# --- Cinto (consumíveis) ------------------------------------------------------------

## Teclas 1..3: usa o consumível daquele espaço do cinto.
func _usar_cinto(i: int) -> void:
	if _morto or _transicao or _inv_aberto or _loja_aberta or cambaleio > 0.0 or _rolando > 0.0 or _bebendo or _altura > 0.0:
		return
	if i >= bolsa.cinto.size():
		_avisar_item("Nada no cinto [%d]" % (i + 1))
		Som.ui("nao")
		return
	if _acao_t > 0.0:
		if _pode_encadear() or _tempo < _impacto_em:
			_cancelar_acao()
		else:
			return
	var base: String = bolsa.cinto[i]["base"]
	var item := bolsa.gastar_cinto(i)
	match Itens.BASES[base]["uso"]:
		"arremesso": _arremessar_consumivel(item)
		"tiro": _lancar_faca(item)
		_: _aplicar_buff(item)
	if _auto:
		print("[bot] usou %s" % item["nome"])


func _alvo_lancamento(max_dist: float) -> Vector3:
	var alvo := _ponto_mouse() if not _auto and _acao_teste == "" else _alvo_arremesso_bot()
	alvo.y = 0.0
	var para := alvo - jogador.position
	para.y = 0.0
	if para.length() > max_dist:
		alvo = jogador.position + para.normalized() * max_dist
	return Vector3(alvo.x, 0, alvo.z)


## Bombas e isca: voam em arco até o mouse.
func _arremessar_consumivel(item: Dictionary) -> void:
	var alvo := _alvo_lancamento(7.0)
	var para := alvo - jogador.position
	para.y = 0.0
	if para.length() > 0.2:
		jogador.rotation.y = atan2(para.x, para.z)
	jogador.velocidade = 1.4
	jogador.tocar(E.ARREMESSO)
	_acao_t = 0.42
	_impacto_em = _tempo + 0.15
	_encadear_ok = true
	await get_tree().create_timer(0.15, false).timeout
	if _morto:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = ModelosItens.malha(item)
	mi.scale = Vector3.ONE * 0.8
	sala.add_child(mi)
	var inicio := jogador.position + Vector3(0, 1.3, 0) + _frente() * 0.3
	var dist := inicio.distance_to(alvo)
	var dur := clampf(dist / 11.0, 0.25, 0.6)
	Som.tocar("arremesso", jogador.position, -6.0, 1.3)
	var tw := mi.create_tween()
	tw.tween_method(func(k: float):
		mi.position = inicio.lerp(alvo + Vector3(0, 0.15, 0), k) + Vector3(0, dist * 0.35 * 4.0 * k * (1.0 - k), 0)
		mi.rotation = Vector3(k * 9.0, k * 4.0, 0), 0.0, 1.0, dur)
	tw.tween_callback(func():
		var pos := mi.position
		mi.queue_free()
		if sala:
			_efeito_lancado(item["base"], Vector3(pos.x, 0, pos.z)))


func _efeito_lancado(base: String, pos: Vector3) -> void:
	match base:
		"bomba_gelo", "bomba_brasa":
			var gelo := base == "bomba_gelo"
			var el := "gelo" if gelo else "fogo"
			_explosao(pos + Vector3(0, 0.3, 0), [el], 1.6)
			_poeira(pos, 1.0)
			tremer(0.5)
			Som.tocar("el_" + el, pos, 0.0, 0.9)
			Som.tocar("impacto_pesado", pos, -4.0, 1.2)
			ideias.impacto(pos, 2.2, [el], false)
			var dano := maxi(1, roundi(_dano_base() * (0.5 if gelo else 0.8) * _mult_dano()))
			for e in sala.inimigos.duplicate():
				var para: Vector3 = (e["rig"] as RigVoxel).position - pos
				para.y = 0.0
				if para.length() > 2.2:
					continue
				_ferir(e, para.normalized() if para.length() > 0.05 else Vector3.FORWARD, dano, false, 1.2, false)
				if not sala.inimigos.has(e):
					continue
				if gelo:
					e["gelo"] = 3.5
					e["gelo_nivel"] = 3
				else:
					e["queima"] = 4.5
					e["queima_dps"] = 1.0
		"sinal_grudento":
			ideias.colar_sinal(pos)
		"isca":
			var mi := MeshInstance3D.new()
			mi.mesh = ModelosItens.malha(Itens.consumivel("isca"))
			mi.position = pos
			sala.add_child(mi)
			isca_pos = pos
			isca_t = 6.0
			Som.tocar("passo", pos, -2.0, 0.6)
			_avisar_item("A isca atrai os bichos...")
			var tw := mi.create_tween()
			tw.tween_interval(6.0)
			tw.tween_property(mi, "scale", Vector3.ONE * 0.05, 0.3)
			tw.tween_callback(mi.queue_free)


## Facas: tiro reto e rápido que interrompe quem está preparando um golpe.
func _lancar_faca(item: Dictionary) -> void:
	var alvo := _alvo_lancamento(12.0)
	var dir := alvo - jogador.position
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.1 else _frente()
	jogador.rotation.y = atan2(dir.x, dir.z)
	jogador.velocidade = 1.8
	jogador.tocar(E.ARREMESSO)
	_acao_t = 0.26
	_impacto_em = _tempo + 0.08
	_encadear_ok = true
	var no := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = ModelosItens.malha(item)
	mi.rotation = Vector3(PI * 0.5, 0, 0)
	mi.scale = Vector3.ONE * 0.6
	no.add_child(mi)
	sala.add_child(no)
	no.global_position = jogador.position + Vector3(0, 1.05, 0) + dir * 0.45
	no.rotation.y = atan2(dir.x, dir.z)
	var tw := mi.create_tween().set_loops()
	tw.tween_property(mi, "rotation:x", PI * 0.5 + TAU, 0.18).from(PI * 0.5)
	_tiros.append({
		"no": no, "vel": dir * 18.0, "vida": 0.9,
		"dano": maxi(1, roundi(_dano_base() * 0.5 * _mult_dano())), "postura": 1.5,
		"perfura": false, "atingidos": [],
	})
	Som.tocar("esquiva", jogador.position, -5.0, 1.8)


## Óleo, pedra, tônico, pó, sinalizador, bandagem: efeito com tempo.
func _aplicar_buff(item: Dictionary) -> void:
	var base: String = item["base"]
	jogador.velocidade = 1.7
	jogador.tocar(E.BEBER)
	_acao_t = 0.6
	_impacto_em = -10.0
	_na_mao(ModelosItens.malha(item), 0.55)
	match base:
		"oleo_brasa":
			_buffs["oleo"] = 25.0
			Som.tocar("el_fogo", jogador.position, -2.0)
			_explosao(jogador.position + Vector3(0, 0.9, 0), ["fogo"], 0.6)
			_avisar_item("Arma untada: golpes queimam")
		"pedra_amolar":
			_buffs["amolar"] = 20.0
			Som.tocar("bloqueio", jogador.position, -6.0, 1.6)
			_faiscas(jogador.position + Vector3(0, 1.0, 0) + _frente() * 0.4, 0.8)
			_avisar_item("Afiada: +50% de dano")
		"tonico_ferro":
			_buffs["ferro"] = 15.0
			Som.tocar("cura", jogador.position, -4.0, 0.7)
			_avisar_item("Pele de ferro: metade do dano")
		"po_eco":
			_buffs["eco"] = 6.0
			_explosao(jogador.position + Vector3(0, 0.6, 0), ["abismo"], 1.4)
			Som.tocar("teleporte", jogador.position, -4.0, 0.7)
			for e in sala.inimigos:
				if e.get("estado_ia", "") == "combate" and not e.get("chefe", false):
					ia._cancelar(e)
					e["estado_ia"] = "suspeito"
					e["suspeita"] = 0.3
					e["recarga"] = 1.5
			_avisar_item("Sumiu na nuvem de eco")
		"sinalizador":
			_buffs["sinal"] = 60.0
			if is_instance_valid(_luz_sinal):
				_luz_sinal.queue_free()
			_luz_sinal = OmniLight3D.new()
			_luz_sinal.light_color = Color("#ffd27a")
			_luz_sinal.light_energy = 3.5
			_luz_sinal.omni_range = maxf(sala.w, sala.d) * 1.2 + 4.0
			_luz_sinal.omni_attenuation = 0.6
			_luz_sinal.position = Vector3(jogador.position.x, 4.5, jogador.position.z)
			sala.add_child(_luz_sinal)
			Som.tocar("el_fogo", jogador.position, -4.0, 1.5)
			_avisar_item("A sala inteira se acende")
			_aplicar_escuridao()
		"cristal_luz":
			_explosao(jogador.position + Vector3(0, 1.6, 0), ["gelo"], 0.6)
			Som.tocar("morte_estilhacar", jogador.position, -8.0, 1.7)
			ideias.recarregar_farol(60.0, "cristal")
		"bandagem":
			_buffs["bandagem"] = 4.0
			Som.tocar("item_pegar", jogador.position, -6.0, 0.8)
			_avisar_item("Enfaixando: cura aos poucos")


func _processar_buffs(delta: float) -> void:
	isca_t = maxf(0.0, isca_t - delta)
	if isca_t <= 0.0:
		isca_pos = Vector3.INF
	for k: String in _buffs.keys():
		_buffs[k] -= delta
		if k == "bandagem" and not _morto:
			_bandagem_acum += delta * 0.75
			if _bandagem_acum >= 1.0:
				_bandagem_acum -= 1.0
				_curar(1)
		if _buffs[k] <= 0.0:
			_buffs.erase(k)
			if k == "sinal" and is_instance_valid(_luz_sinal):
				var luz := _luz_sinal
				var tw := luz.create_tween()
				tw.tween_property(luz, "light_energy", 0.0, 1.0)
				tw.tween_callback(luz.queue_free)
				tw.tween_callback(_aplicar_escuridao)
	if _buffs.has("oleo") and _malha_arma and is_instance_valid(_malha_arma):
		_malha_arma.set_instance_shader_parameter("aura", Color(1, 0.45, 0.1, 0.8 + 0.4 * sin(_tempo * 9.0)))


# --- Rastro dos golpes ----------------------------------------------------------------

const ESTADOS_GOLPE := [E.GOLPE_LADO, E.GOLPE_REVES, E.GIRO, E.FORTE, E.CORTE, E.VARRER, E.ESTOCADA, E.PANCADA, E.MERGULHO]


## Fita de luz entre a base e a ponta da arma (ou da bolsa) durante o golpe.
func _atualizar_rastro(delta: float) -> void:
	if _rastro == null:
		_rastro = MeshInstance3D.new()
		_rastro.mesh = ImmediateMesh.new()
		_rastro.top_level = true
		_rastro.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.no_depth_test = false
		_rastro.material_override = mat
		add_child(_rastro)
	var golpeando := jogador.acao_atual() in ESTADOS_GOLPE and not _morto
	if golpeando:
		var base := Vector3.ZERO
		var ponta := Vector3.ZERO
		var ok := false
		if _usando_arma() and _malha_arma and is_instance_valid(_malha_arma) and not _golpe_da_arma().has("tiro"):
			var alt := _malha_arma.mesh.get_aabb().size.y
			base = _malha_arma.global_transform * Vector3(0, alt * 0.35, 0)
			ponta = _malha_arma.global_transform * Vector3(0, alt, 0)
			ok = true
		elif jogador.bolsa_na_mao and not _usando_arma():
			var nb := jogador.no_parte("bolsa")
			if nb:
				ponta = nb.global_transform * (CENTRO_BOLSA * 1.6)
				base = nb.global_transform * (CENTRO_BOLSA * 0.6)
				ok = true
		if ok:
			_rastro_pts.push_front([base, ponta, _tempo])
	var vida := 0.16
	while not _rastro_pts.is_empty() and _tempo - float(_rastro_pts[-1][2]) > vida:
		_rastro_pts.pop_back()
	var im := _rastro.mesh as ImmediateMesh
	im.clear_surfaces()
	if _rastro_pts.size() < 2:
		return
	var els := _elementos_atuais()
	var cor := Color(1.0, 0.95, 0.85)
	if not els.is_empty():
		cor = Bolsa.ELEMENTOS[els[0]]["cor"]
	elif _usando_arma():
		cor = Itens.cor_raridade(_arma().get("raridade", 0)).lerp(Color.WHITE, 0.55)
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for pt: Array in _rastro_pts:
		var k := 1.0 - clampf((_tempo - float(pt[2])) / vida, 0.0, 1.0)
		var c := Color(cor.r, cor.g, cor.b, 0.55 * k * k)
		im.surface_set_color(Color(c.r, c.g, c.b, 0.0))
		im.surface_add_vertex(pt[0])
		im.surface_set_color(c)
		im.surface_add_vertex(pt[1])
	im.surface_end()


func _alternar_agachar() -> void:
	if _morto:
		return
	agachado = not agachado
	jogador.agachado = agachado
	Som.tocar("guarda", jogador.position, -16.0, 0.7)


## Descansar na fogueira: enche os frascos e a vida, mas os mortos do andar
## se levantam (menos o guardião).
# --- Fogueira: sentar, recuperar e fundir gemas ---------------------------------

const CURA_FOGUEIRA_FRAC := 0.6
const CURA_FOGUEIRA_INTERVALO := 1.1


func _sentar(fog: Vector3) -> void:
	if ia.em_combate():
		_avisar_item("Não dá para sentar em combate")
		return
	_sentado = true
	_fogueira_atual = fog
	if ideias.combustivel < 100.0:
		ideias.recarregar_farol(100.0, "fogueira")
	_cura_fogueira_t = 0.0
	_vel = Vector3.ZERO
	agachado = true
	jogador.agachado = true
	jogador.rotation.y = atan2(fog.x - jogador.position.x, fog.z - jogador.position.z)
	Som.tocar("cura", jogador.position, -10.0, 0.7)
	if not _inv_aberto:
		_alternar_inventario()
	_painel.selecionar(1 if not bolsa.gemas().is_empty() else 0, 0)
	_desenhar_inventario()


func _levantar() -> void:
	if _sentado and _inv_aberto:
		_alternar_inventario()
	_sentado = false


## Sentado: a vida volta devagar até 60% do máximo.
func _processar_fogueira(delta: float) -> void:
	if not _sentado:
		return
	var teto := ceili(_vida_max() * CURA_FOGUEIRA_FRAC)
	if vida >= teto:
		return
	_cura_fogueira_t += delta
	if _cura_fogueira_t >= CURA_FOGUEIRA_INTERVALO:
		_cura_fogueira_t = 0.0
		_curar(1)
		flutuante(jogador.position + Vector3(0, 1.9, 0), "+1", Color("#7aff9a"))
		if _inv_aberto:
			_desenhar_inventario()


func _desenhar_fogueira() -> void:
	var arma := _arma()
	var gemas := bolsa.gemas()
	var teto := ceili(_vida_max() * CURA_FOGUEIRA_FRAC)
	var sub := "[color=#9aa3b2]Vida %d/%d" % [vida, _vida_max()]
	sub += ("  ·  [color=#7aff9a]recuperando até %d[/color]" % teto) if vida < teto else "  ·  o fogo não cura além disso"
	sub += "[/color]"
	if not arma.is_empty():
		var engastes := Itens.engastes(arma)
		var ocupados: Array = arma.get("gemas", [])
		sub += "\n[color=#e9dfc8]%s[/color] [color=#7d8696]· engastes %d/%d[/color]" % [arma["nome"], ocupados.size(), engastes]
		for g: Dictionary in ocupados:
			sub += "  [color=#%s]◆ %s %s[/color]" % [Itens.GEMAS[g["el"]]["cor"].to_html(false), Itens.GEMAS[g["el"]]["nome"], Bolsa._romano(g["nivel"])]
	var rodape := "[color=#7d8696]E fundir a gema escolhida na arma da mão · gema igual sobe de nível (até III)"
	if _fogueira_atual == sala.fogueira_pos:
		rodape += "\nR descansar de verdade: enche vida e frascos, mas os mortos se levantam"
	rodape += "\nEsc levantar[/color]"
	_painel.montar("Fogueira", sub, [
		{"titulo": "ARMA NA MÃO", "itens": [arma] if not arma.is_empty() else [{}], "rotulos": ["Mão"], "colunas": 1},
		{"titulo": "GEMAS NA MOCHILA  %d" % gemas.size() + ("  ·  nenhuma: elas aparecem raramente pelos andares" if gemas.is_empty() else ""), "itens": gemas, "colunas": 7, "vagas": maxi(7, gemas.size())},
	], rodape)
	_mostrar_cartao(_painel.item_selecionado())


func _fundir_selecionada() -> void:
	var g := _painel.item_selecionado()
	if g.is_empty() or Itens.categoria(g) != "gema":
		_avisar_item("Escolha uma gema")
		return
	var arma := _arma()
	var motivo := Itens.fundir(arma, g)
	if motivo != "":
		_avisar_item(motivo)
		Som.ui("nao")
		return
	bolsa.remover(g)
	var cor: Color = Itens.GEMAS[g["elemento"]]["cor"]
	var fx := _fx("fogo", "explosao", 1.2)
	fx.position = _fogueira_atual + Vector3(0, 0.7, 0)
	sala.add_child(fx)
	var luz := OmniLight3D.new()
	luz.light_color = cor
	luz.light_energy = 8.0
	luz.omni_range = 5.0
	luz.position = _fogueira_atual + Vector3(0, 1.0, 0)
	sala.add_child(luz)
	luz.create_tween().tween_property(luz, "light_energy", 0.0, 0.9).finished.connect(luz.queue_free)
	Som.tocar("equipar", jogador.position, 0.0, 0.7)
	Som.tocar("despertar", jogador.position, -6.0, 1.4)
	tremer(0.3)
	_avisar_item("%s fundida em %s  ·  %s %s" % [g["nome"], arma["nome"], Itens.GEMAS[g["elemento"]]["nome"], Bolsa._romano(Itens.nivel_gema(arma, g["elemento"]))])
	_atualizar_bolsa()
	_desenhar_inventario()


func _descansar() -> void:
	if ia.em_combate():
		_avisar_item("Não dá para descansar em combate")
		return
	_transicao = true
	Som.tocar("cura", null, -3.0, 0.8, 0.0)
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 0.85, 0.6)
	tw.tween_callback(func():
		vida = _vida_max()
		frascos = frascos_max()
		postura = 0.0
		for s in andar["salas"]:
			if s["tipo"] != "escada":
				s["mortos"].clear()
		_mostrar_titulo("Você descansa junto ao fogo", "Os frascos se enchem. Em algum lugar, os mortos se levantam."))
	tw.tween_interval(0.6)
	tw.tween_property(_fade, "color:a", 0.0, 0.8)
	tw.tween_callback(func(): _transicao = false)


# --- Pulo, mergulho e deslize ---------------------------------------------------

func _pular() -> void:
	if _pode_encadear():
		_cancelar_acao()
	if _altura > 0.0 or _morto or _transicao or _carregando or _inv_aberto or _acao_t > 0.0 or cambaleio > 0.0 or _rolando > 0.0:
		return
	_vel_y = 6.0
	_altura = 0.01
	jogador.no_ar = true
	agachado = false
	jogador.agachado = false
	ruido = maxf(ruido, 3.0)
	Som.tocar("pulo", jogador.position, -6.0)


## Clique no ar: para no alto erguendo a bolsa e despenca com tudo.
func _mergulhar() -> void:
	if _mergulho != 0 or not jogador.bolsa_na_mao:
		return
	_mergulho = 1
	_t_mergulho = 0.0
	_vel_y = 0.0
	_acao_t = 0.9
	ataque_id += 1
	jogador.tocar(E.MERGULHO)
	Som.tocar("golpe_pesado", jogador.position, -3.0, 1.1)


func _fisica_pulo(delta: float) -> void:
	if _altura <= 0.0 and _mergulho == 0:
		return
	if _mergulho == 1:
		_t_mergulho += delta
		if _t_mergulho >= 0.14:
			_mergulho = 2
			_vel_y = -15.0
	else:
		_vel_y -= GRAVIDADE * delta
	_altura += _vel_y * delta
	if _altura <= 0.0:
		_altura = 0.0
		_vel_y = 0.0
		jogador.no_ar = false
		Som.tocar("aterrissagem", jogador.position, -6.0)
		# caiu em cima de um caixote: escorrega para fora dele
		if not sala.pode_andar(jogador.position, 0.35):
			var fora := sala.desviar_obstaculos(jogador.position, 0.36)
			if sala.pode_andar(fora, 0.35):
				jogador.position.x = fora.x
				jogador.position.z = fora.z
		if _mergulho != 0:
			_mergulho = 0
			_acao_t = 0.55
			_bonus_elem = 1
			_aplicar_golpe(true, jogador.position, 2.4 + bolsa.stat("alcance"), 2.0, 1.6, 2.2, true)
			_bonus_elem = 0
			_tremor = 1.0
			_poeira(jogador.position, 1.5)
	jogador.position.y = 0.2 + _altura


## Shift: rolamento na direção em que anda (sem direção: passo para trás).
## Invulnerável no meio do rolamento.
func _esquivar() -> void:
	if _recarga_rolar > 0.0 or _morto or _transicao or _altura > 0.0 or _inv_aberto or _bebendo or cambaleio > 0.0:
		return
	if _acao_t > 0.0:
		var preso := not _encadear_ok and _tempo >= _impacto_em and _acao_t > 0.3
		if preso or _mergulho != 0:
			_guardar_buffer("rolar")
			return
		_cancelar_acao()
	if not _gastar_folego(CUSTO_ROLAR):
		return
	_parar_arco()
	var entrada := Input.get_vector("mover_esquerda", "mover_direita", "mover_cima", "mover_baixo")
	if _auto:
		entrada = Vector2(randf_range(-1, 1), randf_range(-1, 1))
	var para_tras := entrada.length() < 0.1
	_rolar_dir = -_frente() if para_tras else Vector3(entrada.x, 0, entrada.y).rotated(Vector3.UP, YAW_CAMERA).normalized()
	if not para_tras:
		jogador.rotation.y = atan2(_rolar_dir.x, _rolar_dir.z)
	_rolando = DURACAO_ROLAR
	_recarga_rolar = 0.55 * maxf(0.4, 1.0 - _passiva("rolar"))
	jogador.velocidade = 0.45 / DURACAO_ROLAR
	_carregando = false
	jogador.carga = 0.0
	_clique_t = -1.0
	agachado = false
	jogador.agachado = false
	_vel = Vector3.ZERO
	ruido = maxf(ruido, 3.0)
	jogador.tocar(E.DESLIZE if para_tras else E.ROLAR)
	Som.tocar("esquiva", jogador.position, -4.0)
	_poeira(jogador.position, 0.6)


# --- Fôlego -------------------------------------------------------------------

## Gasta fôlego. Com o fôlego zerado não age (a barra pisca e ele arfa);
## com pouco, ainda dá o último golpe (e fica zerado, esperando mais).
func _gastar_folego(qtd: float) -> bool:
	if folego <= 0.5:
		if folego_falta_t <= 0.0:
			Som.tocar("sem_folego", jogador.position, -6.0)
		folego_falta_t = 0.6
		return false
	folego = maxf(0.0, folego - qtd)
	_folego_espera = FOLEGO_ESPERA if folego > 0.0 else FOLEGO_ESPERA * 1.8
	return true


func _processar_folego(delta: float) -> void:
	folego_falta_t -= delta
	if puxando:
		return
	_folego_espera -= delta
	if _folego_espera > 0.0 or _acao_t > 0.0 or _rolando > 0.0:
		return
	var taxa := FOLEGO_REGEN * (0.45 if _guardando and _pode_guardar() else 1.0)
	folego = minf(FOLEGO_MAX, folego + taxa * delta)


# --- Arco: puxar, tremer, soltar ----------------------------------------------------

func _e_arco() -> bool:
	return _usando_arma() and _arma().get("base", "") == "arco"


## Segurando o clique com o arco: a corda vem devagar (pesada), a mira balança
## no começo, firma no meio e, segurando demais, o braço cansa e treme.
func _puxar_arco(delta: float) -> void:
	if not puxando:
		if _acao_t > 0.0 or _rolando > 0.0 or cambaleio > 0.0 or _altura > 0.0 or _bebendo:
			return
		if not _gastar_folego(CUSTO_PUXAR):
			_clique_t = -1.0
			return
		puxando = true
		_carregando = true
		_carga_cheia = false
		puxada = 0.0
		_segurando_max = 0.0
		_som_tensao_t = 0.5
		_buffer = ""
		Som.tocar("arco_puxar", jogador.position, -2.0, 1.0, 0.05)
	var vel := maxf(0.5, 1.0 + bolsa.stat("ataque") + _arma()["stats"].get("ataque", 0.0))
	if puxada < 1.0:
		# a corda resiste: rápido no começo, cada vez mais pesada no fim
		puxada = minf(1.0, puxada + delta * vel / TEMPO_PUXAR * (1.35 - 0.7 * puxada))
		if puxada >= 1.0:
			_carga_cheia = true
			Som.tocar("carga_max", jogador.position, -12.0, 1.8, 0.0)
	else:
		_segurando_max += delta
		folego = maxf(0.0, folego - DRENO_ARCO * delta)
		_som_tensao_t -= delta
		if _som_tensao_t <= 0.0:
			_som_tensao_t = 0.45
			Som.tocar("arco_tensao", jogador.position, -9.0 + minf(_segurando_max * 3.0, 6.0), 1.0, 0.05)
	fadiga_arco = clampf((_segurando_max - 0.7) / 1.5, 0.0, 1.0)
	if folego <= 0.5:
		fadiga_arco = minf(1.0, fadiga_arco + 0.6)
	var instavel := 0.2 * pow(1.0 - puxada, 1.5) + 0.012 + 0.2 * fadiga_arco
	desvio_mira = (sin(_tempo * 4.7) * 0.6 + sin(_tempo * 9.3 + 1.3) * 0.4) * instavel
	jogador.carga = maxf(0.01, puxada)
	jogador.tremor_arco = fadiga_arco
	_tremor = maxf(_tremor, 0.03 * puxada + 0.16 * fadiga_arco)
	_brilho_golpe = maxf(_brilho_golpe, puxada * 0.35)
	_atualizar_linha_mira()


## Direção do tiro agora: mouse + o balanço da mira.
func _dir_arco() -> Vector3:
	var para := _ponto_mouse() - jogador.position
	para.y = 0.0
	var d := para.normalized() if para.length() > 0.3 else _frente()
	return d.rotated(Vector3.UP, desvio_mira)


func _atualizar_linha_mira() -> void:
	if _linha_mira == null:
		_linha_mira = MeshInstance3D.new()
		var caixa := BoxMesh.new()
		caixa.size = Vector3(0.035, 0.01, 1.0)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.no_depth_test = true
		caixa.material = mat
		_linha_mira.mesh = caixa
		_linha_mira.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_linha_mira)
	var d := _dir_arco()
	var comp := 1.5 + 6.0 * puxada
	_linha_mira.visible = true
	_linha_mira.global_position = jogador.position + Vector3(0, 0.06, 0) + d * (0.5 + comp * 0.5)
	_linha_mira.rotation = Vector3(0, atan2(d.x, d.z), 0)
	_linha_mira.scale = Vector3(1.0, 1.0, comp)
	var perfeito := puxada >= 1.0 and _segurando_max < 0.7
	var cor := Color(0.9, 0.85, 0.7).lerp(Color(1.0, 0.75, 0.25), puxada)
	if perfeito:
		cor = Color(1.0, 0.95, 0.6)
	cor = cor.lerp(Color(1.0, 0.25, 0.15), fadiga_arco)
	cor.a = 0.15 + 0.45 * puxada + (0.25 if perfeito else 0.0)
	(_linha_mira.mesh.surface_get_material(0) as StandardMaterial3D).albedo_color = cor


func _parar_arco() -> void:
	if not puxando:
		return
	puxando = false
	_carregando = false
	jogador.carga = 0.0
	jogador.tremor_arco = 0.0
	fadiga_arco = 0.0
	puxada = 0.0
	if _linha_mira:
		_linha_mira.visible = false


## Solta a corda: pouco puxado = flecha fraca; puxado até o fim e solto logo
## = TIRO PERFEITO (mais dano, atravessa); segurou demais = treme e erra.
func _soltar_arco() -> void:
	var p := puxada
	var perfeito := p >= 1.0 and _segurando_max < 0.7
	var dir := _dir_arco()
	_parar_arco()
	if _morto or cambaleio > 0.0:
		return
	var g := _golpe_da_arma()
	var mult := 0.3 + 0.95 * p
	var vel := 0.45 + 0.75 * p
	if perfeito:
		mult *= 1.6
		vel *= 1.15
	jogador.rotation.y = atan2(dir.x, dir.z)
	ataque_id += 1
	_acao_t = 0.32
	_impacto_em = _tempo
	ruido = maxf(ruido, 2.5)
	jogador.velocidade = 1.0
	jogador.tocar(E.DISPARO)
	_disparar_jogador(g, 0.0, dir, mult, vel, perfeito)
	_impulso = -dir * (0.6 + 1.2 * p)
	_tremor = maxf(_tremor, 0.15 + 0.35 * p)
	if p < 0.3:
		Som.tocar("arco_fraco", jogador.position, -4.0)
	if perfeito:
		Som.tocar("carga_max", jogador.position, -6.0, 1.3, 0.0)
		_avisar_item("TIRO PERFEITO!")


# --- Pedaços arrancados e aniquilação ----------------------------------------------

const MIOLO := {
	"Golens": Color(0.16, 0.15, 0.18), "Entidades": Color(0.35, 0.08, 0.55),
	"Aranhas": Color(0.28, 0.38, 0.05),
}


## Golpe que não mata: abre um buraco no corpo do bicho e os voxels voam.
func _arrancar(e: Dictionary, dir: Vector3, dano: int, pesado: bool) -> void:
	var rig: RigVoxel = e["rig"]
	if not is_instance_valid(rig):
		return
	if not e.has("_miolo"):
		var grupo: String = CriaturasVoxel.INFO.get(e["nome"], {}).get("grupo", "")
		e["_miolo"] = MIOLO.get(grupo, Color(0.4, 0.04, 0.04))
		rig.definir_miolo(e["_miolo"])
	var frac := clampf(float(dano) / maxf(1.0, e["hp_max"]), 0.05, 0.6)
	var raio := 1.4 + 3.2 * frac + (0.8 if pesado else 0.0)
	var altura := randf_range(0.45, 1.25) * (1.6 if CriaturasVoxel.INFO.get(e["nome"], {}).get("grupo", "") == "Golens" else 1.0)
	var lado := Vector3(-dir.z, 0, dir.x) * randf_range(-0.25, 0.25)
	var ponto := rig.global_position + Vector3(0, altura, 0) - dir * 0.8 + lado
	var soltos := rig.abrir_buraco(ponto, raio)
	if soltos.is_empty():
		return
	Lascas.soltar(sala, soltos, rig.tamanho_voxel, dir, 1.0 + 2.5 * frac, e["_miolo"], rig.global_position.y)
	Som.tocar("arrancar", ponto, -5.0)


## Morreu num golpe só: explode com tudo (câmera lenta, clarão, onda de choque).
func _aniquilar(e: Dictionary) -> void:
	var rig: RigVoxel = e["rig"]
	var dir: Vector3 = e.get("_dir_golpe", Vector3.ZERO)
	rig.super_morte = true
	rig.estilo_morte = RigVoxel.Morte.EXPLODIR
	rig.empurrao = dir * 1.4 + Vector3(0, 0.4, 0)
	var c := rig.global_position + Vector3(0, 0.8, 0)
	Som.tocar("aniquilar", c, 1.0)
	flutuante(c + Vector3(0, 1.3, 0), "ANIQUILADO!", Color("#ffd36b"))
	_tremor = 1.6
	_brilho_golpe = 1.0
	vinheta = maxf(vinheta, 0.25)
	if _captura.is_empty():
		_lenta_ate = Time.get_ticks_msec() + 420
		Engine.time_scale = 0.2
		get_tree().create_timer(0.42, true, false, true).timeout.connect(func():
			if Time.get_ticks_msec() >= _lenta_ate - 5:
				Engine.time_scale = 1.0)
	var cor: Color = rig.cor_magia
	# clarão
	var luz := OmniLight3D.new()
	luz.light_color = cor.lerp(Color.WHITE, 0.5)
	luz.omni_range = 9.0
	sala.add_child(luz)
	luz.global_position = c
	var tw := luz.create_tween()
	tw.tween_property(luz, "light_energy", 9.0, 0.04).from(0.0)
	tw.tween_property(luz, "light_energy", 0.0, 0.6)
	tw.tween_callback(luz.queue_free)
	# onda de choque no chão
	var anel := MeshInstance3D.new()
	var toro := TorusMesh.new()
	toro.inner_radius = 0.85
	toro.outer_radius = 1.0
	toro.rings = 32
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(cor.r, cor.g, cor.b, 0.9).lerp(Color(1, 1, 1, 0.9), 0.4)
	toro.material = mat
	anel.mesh = toro
	anel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sala.add_child(anel)
	anel.global_position = rig.global_position + Vector3(0, 0.08, 0)
	anel.scale = Vector3(0.3, 0.15, 0.3)
	var tw2 := anel.create_tween().set_parallel()
	tw2.tween_property(anel, "scale", Vector3(5.5, 0.6, 5.5), 0.55).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
	tw2.tween_property(mat, "albedo_color:a", 0.0, 0.55)
	tw2.chain().tween_callback(anel.queue_free)
	var els := _elementos_atuais()
	_explosao(c, els if not els.is_empty() else ["meteoro"], 1.4)
	_faiscas(c, 2.2, cor.lerp(Color.WHITE, 0.3))
	_poeira(rig.global_position, 1.6)
	# os vizinhos sentem o tranco
	for o in sala.inimigos:
		if o == e:
			continue
		var d: Vector3 = (o["rig"] as RigVoxel).position - rig.position
		d.y = 0.0
		if d.length() < 2.6 and d.length() > 0.01:
			o["kb"] = d.normalized() * sqrt(0.6 * 2.0 * IAInimigos.FREIO_KB)


# --- Arremesso da bolsa ---------------------------------------------------------

## Clique direito: a bolsa voa até o mouse e explode ativando todos os itens.
## Ela fica no chão; até pegar de volta, soco ou arma do bolso.
func _arremessar() -> void:
	if not jogador.bolsa_na_mao or _morto or _transicao or _inv_aberto or _acao_t > 0.0 or cambaleio > 0.0 or _rolando > 0.0:
		return
	var alvo := _ponto_mouse() if not _auto and _acao_teste == "" else _alvo_arremesso_bot()
	alvo.y = 0.0
	var para := alvo - jogador.position
	para.y = 0.0
	jogador.rotation.y = atan2(para.x, para.z)
	_carregando = false
	jogador.carga = 0.0
	_acao_t = 0.6
	_impacto_em = _tempo + 0.27
	ataque_id += 1
	jogador.tocar(E.ARREMESSO)
	await get_tree().create_timer(0.27, false).timeout
	if _morto or not jogador.bolsa_na_mao:
		return
	jogador.bolsa_na_mao = false
	Som.tocar("arremesso", jogador.position, -2.0)
	_atualizar_bolsa()
	_bolsa_fora = _criar_bolsa_solta()
	sala.add_child(_bolsa_fora)
	var inicio := jogador.position + Vector3(0, 1.3, 0)
	_bolsa_fora.position = inicio
	_bolsa_voando = true
	# trajetória: quica nas paredes (até 2 vezes); cada quique ativa um item
	var pontos := _trajetoria_bolsa(Vector3(jogador.position.x, 0, jogador.position.z), para, minf(para.length(), 7.0))
	var quiques: Array = pontos["quiques"]
	var caminho: Array = pontos["pontos"]
	var dists: Array = [0.0]
	for i in range(1, caminho.size()):
		dists.append(float(dists[i - 1]) + (caminho[i] as Vector3).distance_to(caminho[i - 1]))
	var total: float = maxf(0.1, dists.back())
	var duracao := clampf(total / 13.0, 0.15, 0.95)
	var feitos := [0]
	var tw := _bolsa_fora.create_tween()
	tw.tween_method(func(t: float):
		if not is_instance_valid(_bolsa_fora) or not _bolsa_voando:
			return
		var d := t * total
		var i := 1
		while i < caminho.size() - 1 and d > float(dists[i]):
			i += 1
		var seg := maxf(0.001, float(dists[i]) - float(dists[i - 1]))
		var s := clampf((d - float(dists[i - 1])) / seg, 0.0, 1.0)
		var chao: Vector3 = (caminho[i - 1] as Vector3).lerp(caminho[i], s)
		var alto := lerpf(1.3, 0.3, t) + (1.2 if i == 1 else 0.6) * 4.0 * s * (1.0 - s)
		var pos := Vector3(chao.x, alto, chao.z)
		_bolsa_fora.position = pos
		_bolsa_fora.rotation = Vector3(t * 9.0, t * 4.0, 0)
		while feitos[0] < quiques.size() and d >= float(dists[quiques[feitos[0]]]):
			_ricochete(feitos[0], caminho[quiques[feitos[0]]])
			feitos[0] += 1
		for e in sala.inimigos:
			if (e["rig"] as RigVoxel).position.distance_to(Vector3(pos.x, 0.2, pos.z)) < 0.8 and pos.y < 2.0:
				_explodir_bolsa()
				return, 0.0, 1.0, duracao)
	tw.tween_callback(func():
		if _bolsa_voando:
			_explodir_bolsa())


## Caminho da bolsa no chão: {"pontos": [...], "quiques": [índices dos pontos de quique]}.
func _trajetoria_bolsa(origem: Vector3, para: Vector3, alcance: float) -> Dictionary:
	var dir := Vector3(para.x, 0, para.z).normalized() if para.length() > 0.1 else _frente()
	var pontos: Array = [origem]
	var quiques: Array = []
	var p := origem
	var restante := maxf(alcance, 0.6)
	var guarda := 0
	while restante > 0.0 and guarda < 200:
		guarda += 1
		var passo := minf(0.2, restante)
		var prox := p + dir * passo
		if not sala.pode_andar(prox, 0.25, true):
			if quiques.size() >= 2:
				break
			var livre_x := sala.pode_andar(p + Vector3(dir.x * passo, 0, 0), 0.25, true)
			var livre_z := sala.pode_andar(p + Vector3(0, 0, dir.z * passo), 0.25, true)
			if not livre_x:
				dir.x = -dir.x
			if not livre_z:
				dir.z = -dir.z
			if livre_x and livre_z:
				dir = -dir
			pontos.append(p)
			quiques.append(pontos.size() - 1)
			restante += 1.5
			continue
		p = prox
		restante -= passo
	# pousa em chão firme (nada de água ou abismo)
	var ultimo: Vector3 = pontos.back()
	for i in 20:
		if sala.pode_andar(p, 0.3):
			break
		p = p.lerp(ultimo, 0.15)
	pontos.append(p)
	return {"pontos": pontos, "quiques": quiques}


## A bolsa bateu na parede: o item k de dentro se ativa ali.
func _ricochete(k: int, ponto: Vector3) -> void:
	Som.tocar("bloqueio", ponto, -3.0, 1.2)
	_poeira(ponto + Vector3(0, 0.5, 0), 0.6)
	if bolsa.itens.is_empty():
		return
	var it: Dictionary = bolsa.itens[k % bolsa.itens.size()]
	var el := ""
	for x: String in Bolsa.ELEMENTOS:
		if it.get("stats", {}).get(x, 0.0) > 0.0:
			el = x
			break
	ataque_id += 1
	_aplicar_golpe(true, Vector3(ponto.x, 0, ponto.z), 1.7, 0.7, 0.9, 1.2)
	if el != "":
		_explosao(ponto + Vector3(0, 0.6, 0), [el], 1.0)
		ideias.impacto(ponto, 1.7, [el], false)
	flutuante(ponto + Vector3(0, 1.6, 0), it["nome"], Itens.cor_raridade(it["raridade"]))


func _criar_bolsa_solta() -> Node3D:
	var no := Node3D.new()
	var origem := jogador.no_parte("bolsa")
	for filho in origem.get_children():
		if filho is MeshInstance3D and filho.name == "Malha":
			var mi := MeshInstance3D.new()
			mi.mesh = (filho as MeshInstance3D).mesh
			mi.position = -CENTRO_BOLSA
			mi.scale = Vector3.ONE * jogador.escala_partes.get("bolsa", 1.0)
			var cor := bolsa.cor_aura()
			mi.set_instance_shader_parameter("aura", Color(cor.r, cor.g, cor.b, cor.a * 0.6))
			no.add_child(mi)
	var luz := OmniLight3D.new()
	var c := bolsa.cor_aura()
	luz.light_color = Color(c.r, c.g, c.b) if c.a > 0.0 else Color("#ffb347")
	luz.light_energy = 1.5
	luz.omni_range = 2.5
	no.add_child(luz)
	for el in bolsa.elementos():
		no.add_child(_fx(el, "aura"))
	return no


## A bolsa estoura: dano dobrado e todos os elementos ativados com força.
func _explodir_bolsa() -> void:
	if not _bolsa_voando or not is_instance_valid(_bolsa_fora):
		return
	_bolsa_voando = false
	var pos := _bolsa_fora.position
	pos.y = 0.0
	_bonus_elem = 2
	var n_el := 0
	for el in bolsa.elementos():
		n_el += bolsa.nivel(el)
	_aplicar_golpe(true, pos, 2.4 + 0.25 * n_el + bolsa.stat("alcance"), 2.0, 2.2, 3.0, true)
	_bonus_elem = 0
	Som.tocar("explosao_bolsa", pos, 0.0)
	ruido = maxf(ruido, 8.0)
	_tremor = 1.0
	_poeira(pos, 1.2)
	_bolsa_fora.position = pos + Vector3(0, 0.35, 0)
	_bolsa_fora.rotation = Vector3(PI * 0.5, randf() * TAU, 0)
	if _auto:
		print("[bot] arremessou a bolsa")


func _pegar_moedas() -> void:
	for m in sala.moedas_chao.duplicate():
		var no: Node3D = m["no"]
		var dist := _dist_chao(no.position)
		if dist < 2.2:
			# imã: as moedas correm para o explorador
			var alvo := Vector3(jogador.position.x, no.position.y, jogador.position.z)
			no.position = no.position.move_toward(alvo, get_process_delta_time() * (4.0 + (2.2 - dist) * 4.0))
		if dist < 0.5:
			var qtd := sala.pegar_moedas(m)
			moedas += qtd
			Som.tocar("moeda", jogador.position, -6.0, 1.0, 0.1)
			_atualizar_moedas()
			_avisar_item("+%d moedas" % qtd)


func _atualizar_moedas() -> void:
	_hud_moedas.text = "◆ %d moedas" % moedas


func _pegar_bolsa_do_chao() -> void:
	if jogador.bolsa_na_mao or _bolsa_voando or not is_instance_valid(_bolsa_fora):
		return
	if _dist_chao(_bolsa_fora.position) < 0.9:
		_recolher_bolsa()


func _recolher_bolsa() -> void:
	if is_instance_valid(_bolsa_fora):
		_bolsa_fora.queue_free()
	_bolsa_fora = null
	_bolsa_voando = false
	if not jogador.bolsa_na_mao:
		jogador.bolsa_na_mao = true
		_atualizar_bolsa()
		_explosao(jogador.position + Vector3(0, 0.9, 0), bolsa.elementos(), 0.3)
		Som.tocar("recolher_bolsa", jogador.position, -4.0)


## Aplica um golpe: `area` = círculo em volta de `centro`; senão, cone à frente
## do jogador até `alcance`. Usa os elementos da bolsa (ou da arma do bolso).
## `postura_mult` = quanto enche a postura; `pesado` = derruba inimigos leves.
## Drop por RNG (cada jogador sorteia o seu): chance de item por inimigo,
## raridade sorteada pelos pesos de Itens.RARIDADES (subindo com o andar,
## elites e chefes). Às vezes moedas, consumíveis ou uma gema.
func _espolio_aleatorio(e: Dictionary, onde: Vector3) -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var chefe: bool = e.get("chefe", false)
	var elite: bool = e.get("afixo", "") != ""
	var invocado: bool = e.get("indice", 0) == -2
	var chance := 0.03 if invocado else 0.16
	var bonus := 0
	var n := 1
	if elite:
		chance = 0.75
		bonus = 1
	if chefe:
		chance = 1.0
		bonus = 2
		n = 3
	chance += 0.02 * (_numero - 1)
	for i in n:
		if rng.randf() < chance:
			sala.largar_item(Itens.gerar(rng, _numero, bonus), onde, 1.0)
	if rng.randf() < (0.04 if invocado else 0.35):
		sala.largar_moedas(rng.randi_range(1, 4) + 2 * _numero, onde)
	if rng.randf() < 0.06:
		var opcoes := ["bandagem", "facas", "bomba_brasa", "bomba_gelo", "oleo_brasa", "pedra_amolar", "sinal_grudento", "cristal_luz"]
		sala.largar_item(Itens.consumivel(opcoes[rng.randi() % opcoes.size()]), onde, 0.8)
	if rng.randf() < (0.5 if chefe else 0.03):
		sala.largar_item(Itens.gema_aleatoria(rng, _numero), onde, 0.9)


## Caixotes de madeira no alcance do golpe quebram e às vezes soltam moedas.
func _quebrar_caixotes(area: bool, centro: Vector3, alcance: float, arco: float) -> void:
	var frente := _frente()
	for cx: Dictionary in sala.caixotes.duplicate():
		var para: Vector3 = cx["pos"] - (centro if area else jogador.position)
		para.y = 0.0
		var dist := para.length()
		if dist > alcance + 0.4:
			continue
		if not area and dist > 0.6 and frente.dot(para.normalized()) < minf(arco, 0.2):
			continue
		_quebrar_caixote(cx)


## Quebra um caixote (o meu golpe ou, no co-op, o de um amigo).
func _quebrar_caixote(cx: Dictionary, remoto := false) -> void:
	if coop and not remoto:
		coop.enviar_caixote(int(cx["k"]))
	var p: Vector3 = cx["pos"]
	sala.quebrar_caixote(cx)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#7a5230")
	for i in 10:
		var lasca := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(randf_range(0.08, 0.25), 0.06, randf_range(0.08, 0.3))
		b.material = mat
		lasca.mesh = b
		sala.add_child(lasca)
		lasca.position = p + Vector3(randf_range(-0.2, 0.2), 0.5, randf_range(-0.2, 0.2))
		var alvo := lasca.position + Vector3(randf_range(-1.4, 1.4), 0.0, randf_range(-1.4, 1.4))
		alvo.y = 0.05
		var tw := lasca.create_tween()
		tw.tween_property(lasca, "position", alvo + Vector3(0, 0.9, 0), 0.18).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(lasca, "rotation", Vector3(randf() * 6, randf() * 6, randf() * 6), 0.5)
		tw.tween_property(lasca, "position", alvo, 0.25).set_ease(Tween.EASE_IN)
		tw.tween_interval(1.5)
		tw.tween_property(lasca, "scale", Vector3.ZERO, 0.4)
		tw.tween_callback(lasca.queue_free)
	_poeira(p + Vector3(0, 0.3, 0), 0.7)
	Som.tocar("bloqueio", p, -2.0, 0.6)
	var sorte := randf()
	if sorte < 0.55:
		sala.largar_moedas(randi_range(2, 6) + 2 * _numero, p)
	elif sorte < 0.62:
		var opcoes := ["bandagem", "facas", "bomba_brasa", "bomba_gelo", "isca", "sinal_grudento"]
		sala.largar_item(Itens.consumivel(opcoes[randi() % opcoes.size()]), p, 0.5)


func _aplicar_golpe(area: bool, centro: Vector3, alcance: float, mult: float, forca_fx: float, postura_mult := 1.0, pesado := false, arco := 0.05) -> bool:
	if pesado:
		_checar_secretas(centro, alcance)
	var frente := _frente()
	var critico := randf() < bolsa.stat("critico")
	var dano := maxi(1, roundi(_dano_base() * mult * _mult_dano() * (2.0 if critico else 1.0)))
	var acertou := false
	var ferido := false
	for e in sala.inimigos.duplicate():
		var rig: RigVoxel = e["rig"]
		var para := rig.position - (centro if area else jogador.position)
		para.y = 0.0
		var dist := para.length()
		if dist > alcance:
			continue
		if not area and dist > 0.4 and frente.dot(para.normalized()) < arco:
			continue
		acertou = true
		if _ferir(e, para.normalized() if dist > 0.01 else frente, dano, true, postura_mult, pesado):
			ferido = true
	_quebrar_caixotes(area, centro, alcance, arco)
	if ferido:
		Som.tocar("impacto_pesado" if pesado else "impacto", centro, -1.0)
		_hitstop(0.1 if pesado else 0.05)
	if ferido and critico:
		_tremor = 1.0
		_avisar_item("CRÍTICO!")
	# Meteoro: o impacto espalha em área.
	var met := _nivel("meteoro")
	if met > 0:
		var raio := 1.0 + 0.4 * met
		for e in sala.inimigos.duplicate():
			var para := (e["rig"] as RigVoxel).position - centro
			para.y = 0.0
			if para.length() < raio and e.get("_atingido_em", -1.0) != _tempo:
				_ferir(e, para.normalized(), 1, false, 0.5, false)
		_tremor = maxf(_tremor, 0.5 + 0.15 * met)
	_brilho_golpe = 1.0
	var els := _elementos_atuais()
	ideias.impacto(centro, alcance, els, pesado)
	if els.is_empty():
		_poeira(centro + Vector3(0, 0.2, 0), 0.5 * forca_fx)
	else:
		_explosao(centro + Vector3(0, 0.25, 0), els, forca_fx * (1.0 if acertou else 0.6))
		for el: String in els:
			Som.tocar("el_" + el, centro, -7.0 if acertou else -12.0)
	return acertou


## Multiplicador geral do dano do explorador (bolsa, armas, tiros, escudo).
const FORCA_JOGADOR := 3.0


func _dano_base() -> float:
	return _dano_base_cru() * FORCA_JOGADOR


func _dano_base_cru() -> float:
	if _usando_arma():
		var extra := 0.0
		for slot: String in ["capacete", "amuleto"]:
			extra += bolsa.equipado[slot].get("stats", {}).get("dano", 0.0)
		return 1.0 + _arma()["stats"].get("dano", 0.0) + extra + _passiva("dano")
	if jogador.bolsa_na_mao:
		return bolsa.dano()
	return 1.0


## Nível de um elemento no golpe atual (bolsa, ou arma da mão).
func _nivel(el: String) -> int:
	var n := _nivel_base(el)
	if el == "fogo" and _buffs.has("oleo"):
		n = maxi(n, 0) + 1
	return n


func _nivel_base(el: String) -> int:
	if _bolsa_voando or (jogador.bolsa_na_mao and not _usando_arma()):
		var n := bolsa.nivel(el)
		return n + _bonus_elem if n > 0 else 0
	if _usando_arma():
		var n := int(_arma()["stats"].get(el, 0.0) + _passiva(el))
		for slot: String in ["capacete", "amuleto"]:
			n += int(bolsa.equipado[slot].get("stats", {}).get(el, 0.0))
		return n + _bonus_elem if n > 0 else 0
	return 0


func _combo_ativo(a: String, b: String) -> bool:
	return _nivel(a) > 0 and _nivel(b) > 0


func _elementos_atuais() -> Array:
	var lista := []
	for el: String in Bolsa.ELEMENTOS:
		if _nivel(el) > 0:
			lista.append(el)
	return lista


## Dano + efeitos dos elementos. `direto` = acertado pelo golpe (falso = pego
## pela onda do meteoro). Devolve falso se o inimigo bloqueou/aparou.
func _ferir(e: Dictionary, direcao: Vector3, dano: int, direto: bool, postura_mult := 1.0, pesado := false) -> bool:
	# o que vem do atacante (bolsa, gemas, buffs) é calculado aqui, por quem golpeia
	e["_meu_golpe_t"] = _tempo
	var gem := {}
	if direto and _usando_arma():
		for g: Dictionary in _arma().get("gemas", []):
			gem[g["el"]] = g["nivel"]
	var pm := postura_mult * (1.0 + _passiva("postura_pct")) * (1.5 if _buffs.has("amolar") else 1.0)
	if gem.has("agua"):
		pm *= 1.0 + 0.2 * gem["agua"]
	var critico: bool = gem.has("arcano") and randf() < 0.12 * gem["arcano"]
	if critico:
		dano *= 2
	if _combo_ativo("fogo", "gelo") and not jogador.bolsa_na_mao:
		dano += 1
	var els_golpe: Array = _elementos_atuais()
	els_golpe.append_array(gem.keys())
	dano = ideias.aplicar_fraqueza(e, dano, els_golpe)
	var ex := {
		"gem": gem, "crit": critico, "kb": 0.2 * _nivel("meteoro"),
		"fogo": _nivel("fogo") if direto or _combo_ativo("fogo", "meteoro") else 0,
		"gelo": _nivel("gelo") if direto or _combo_ativo("gelo", "meteoro") else 0,
	}
	if coop and coop.cliente():
		# co-op: quem decide é o anfitrião; aqui só o retorno imediato
		coop.ferir_remoto(e, direcao, dano, direto, pm, pesado, ex)
		var rig_c: RigVoxel = e["rig"]
		flutuante(rig_c.position + Vector3(randf_range(-0.25, 0.25), 1.9, 0), str(dano), Color("#fff1d6") if not pesado else Color("#ffc64a"))
		_tremor = maxf(_tremor, 0.4)
		if direto and randf() < minf(0.85, 0.25 * _nivel("abismo") + bolsa.stat("roubo") + ideias.roubo_extra()):
			_curar(1)
		return true
	var r := aplicar_ferida(e, direcao, dano, direto, pm, pesado, ex, 0)
	if r == "ok":
		_tremor = maxf(_tremor, 0.4)
		if direto and randf() < minf(0.85, 0.25 * _nivel("abismo") + bolsa.stat("roubo") + ideias.roubo_extra()):
			_curar(1)
		return true
	resultado_golpe(r)
	return false


## O inimigo reagiu a um golpe meu (local ou vindo do anfitrião).
func resultado_golpe(r: String) -> void:
	match r:
		"bloqueado":
			_tremor = maxf(_tremor, 0.25)
		"aparado":
			_recuar_aparado()
			_avisar_item("Aparado!")


## Aplica um golpe já calculado no inimigo (quem = 0: eu; senão o id do
## jogador da rede que golpeou). Devolve "ok", "bloqueado", "aparado"...
func aplicar_ferida(e: Dictionary, direcao: Vector3, dano: int, direto: bool, pm: float, pesado: bool, ex: Dictionary, quem: int) -> String:
	if not sala.inimigos.has(e):
		return "esquivou"
	var rig: RigVoxel = e["rig"]
	e["_atingido_em"] = _tempo
	ia.mirar_id(quem)
	var r := ia.golpe_do_jogador(e, dano, pm, pesado)
	var ponto := rig.position + Vector3(0, 0.9, 0) - direcao * 0.3
	match r:
		"bloqueado":
			Som.tocar("bloqueio", ponto, -2.0)
			_faiscas(ponto, 0.7)
			return r
		"aparado":
			Som.tocar("aparar", ponto, 0.0)
			_faiscas(ponto, 1.2)
			return r
		"imune":
			Som.tocar("bloqueio", ponto, -4.0, 0.6)
			_faiscas(ponto, 0.5)
			return r
		"esquivou":
			Som.tocar("esquiva", ponto, -6.0)
			flutuante(ponto + Vector3(0, 0.8, 0), "esquivou", Color("#d7a6ff"))
			return r
	var dist_kb: float = (0.5 if pesado else 0.28) * (1.0 if e["perfil"].get("leve", false) else 0.45) + float(ex.get("kb", 0.0))
	if e.get("chefe", false):
		dist_kb *= 0.3
	var dir_kb := Vector3(direcao.x, 0, direcao.z).normalized()
	e["kb"] = dir_kb * sqrt(dist_kb * 2.0 * IAInimigos.FREIO_KB)
	var fogo: int = ex.get("fogo", 0)
	var gelo: int = ex.get("gelo", 0)
	if fogo > 0:
		e["queima"] = 2.5 + 0.5 * fogo
		e["queima_dps"] = 0.45 + 0.35 * fogo
	if gelo > 0:
		e["gelo"] = 2.0 + 0.6 * gelo
		e["gelo_nivel"] = gelo
	var gem: Dictionary = ex.get("gem", {})
	if not gem.is_empty():
		_efeitos_gemas(e, gem, dano, ex.get("crit", false), quem)
	if quem != 0:
		var alt0 := 2.6 if e.get("grupo", "") == "Golens" else 1.9
		flutuante(rig.position + Vector3(randf_range(-0.25, 0.25), alt0, 0), str(dano), Rede.cor_de(quem).lightened(0.4))
	else:
		var alt := 2.6 if e.get("grupo", "") == "Golens" else 1.9
		flutuante(rig.position + Vector3(randf_range(-0.25, 0.25), alt, 0), str(dano), Color("#fff1d6") if not pesado else Color("#ffc64a"))
	# morreu de vida cheia num golpe só = aniquilado; senão arranca um pedaço
	e["_um_golpe"] = direto and e["hp"] >= e["hp_max"] and dano >= e["hp"]
	e["_dir_golpe"] = dir_kb
	if dano < e["hp"]:
		_arrancar(e, dir_kb, dano, pesado)
	_dano_inimigo(e, dano)
	return "ok"


## Efeitos das gemas da arma num golpe que acertou.
func _efeitos_gemas(e: Dictionary, gem: Dictionary, dano: int, critico: bool, quem := 0) -> void:
	var rig: RigVoxel = e["rig"]
	var ponto := rig.position + Vector3(0, 1.0, 0)
	if gem.has("fogo"):
		var n: int = gem["fogo"]
		e["queima"] = maxf(e.get("queima", 0.0), 2.0 + 0.6 * n)
		e["queima_dps"] = maxf(e.get("queima_dps", 0.0), 0.35 + 0.3 * n)
		_explosao_leve(ponto, "fogo", 0.5)
	if gem.has("agua"):
		var n: int = gem["agua"]
		e["gelo"] = maxf(e.get("gelo", 0.0), 1.0 + 0.4 * n)
		e["gelo_nivel"] = maxi(e.get("gelo_nivel", 0), 1)
		_explosao_leve(ponto, "agua", 0.6)
	if gem.has("antivida") and randf() < 0.2 * gem["antivida"]:
		_explosao_leve(ponto, "antivida", 0.6)
		if quem == 0:
			_curar(1)
			flutuante(jogador.position + Vector3(0, 2.0, 0), "+1", Color("#7aff9a"))
		elif coop:
			coop.curar(quem, 1)
	if critico:
		flutuante(ponto + Vector3(0, 1.3, 0), "ARCANO!", Itens.GEMAS["arcano"]["cor"])
		_explosao_leve(ponto, "arcano", 1.0)
		Som.tocar("despertar", ponto, -8.0, 1.6)
	if gem.has("raio"):
		var alvo := {}
		var melhor := 3.5
		for o: Dictionary in sala.inimigos:
			if o == e or o["hp"] <= 0:
				continue
			var d: float = (o["rig"] as Node3D).position.distance_to(rig.position)
			if d < melhor:
				melhor = d
				alvo = o
		if not alvo.is_empty():
			var de := ponto
			var ate: Vector3 = (alvo["rig"] as Node3D).position + Vector3(0, 1.0, 0)
			_arco_eletrico(de, ate)
			var extra := ceili(dano * 0.4 * gem["raio"])
			flutuante(ate + Vector3(0, 0.9, 0), str(extra), Itens.GEMAS["raio"]["cor"])
			_dano_inimigo(alvo, extra)


func _explosao_leve(ponto: Vector3, elemento: String, forca: float) -> void:
	var fx := _fx(elemento, "explosao", forca)
	fx.position = ponto
	sala.add_child(fx)


## Raio que pula entre inimigos: segmentos tortos que somem rápido.
func _arco_eletrico(de: Vector3, ate: Vector3) -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(2.4, 3.2, 4.0)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var raiz := Node3D.new()
	sala.add_child(raiz)
	var pts: Array[Vector3] = [de]
	for i in range(1, 6):
		var k := i / 6.0
		pts.append(de.lerp(ate, k) + Vector3(randf_range(-0.25, 0.25), randf_range(-0.2, 0.2), randf_range(-0.25, 0.25)))
	pts.append(ate)
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var seg := MeshInstance3D.new()
		var caixa := BoxMesh.new()
		caixa.size = Vector3(0.05, 0.05, a.distance_to(b))
		caixa.material = mat
		seg.mesh = caixa
		raiz.add_child(seg)
		seg.position = (a + b) * 0.5
		if not a.is_equal_approx(b):
			seg.look_at(b, Vector3.UP if absf((b - a).normalized().y) < 0.95 else Vector3.RIGHT)
	var luz := OmniLight3D.new()
	luz.light_color = Color("#8fd0ff")
	luz.light_energy = 4.0
	luz.omni_range = 4.0
	luz.position = (de + ate) * 0.5
	raiz.add_child(luz)
	_explosao_leve(ate, "eletrico", 0.8)
	Som.tocar("projetil_impacto", ate, -4.0, 1.6)
	var tw := raiz.create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.25)
	tw.finished.connect(raiz.queue_free)


func _dano_inimigo(e: Dictionary, dano: int) -> void:
	if not sala.inimigos.has(e):
		return
	if coop and coop.cliente():
		coop.dano_remoto(e, dano)
		return
	e["hp"] -= dano
	if e["hp"] <= 0:
		_matar(e)


## Cliente do co-op: o anfitrião avisou que este inimigo morreu.
func matar_copia(e: Dictionary) -> void:
	if sala.inimigos.has(e):
		_matar(e, true)


func _matar(e: Dictionary, copia := false) -> void:
	var rig: RigVoxel = e["rig"]
	if coop and coop.host():
		coop.enviar_morte(e)
	if e.get("_um_golpe", false):
		_aniquilar(e)
	ideias.ao_matar(e, copia)
	if not copia:
		ia._cancelar(e)
		ia.ao_morrer(e)
		if e.get("invasor", false):
			_invasor_morreu(e)
		if e.has("patrulha"):
			(e["patrulha"]["nomes"] as Array).erase(e["nome"])
	if e.has("espolio"):
		var rng_m := RandomNumberGenerator.new()
		rng_m.randomize()
		for i in 2:
			sala.largar_item(Itens.gerar(rng_m, _numero, e["espolio"]), rig.position, 1.0)
		sala.largar_moedas(10 + 4 * _numero, rig.position)
	else:
		_espolio_aleatorio(e, rig.position)
	rig.atordoado = false
	rig.guarda = false
	rig.definir_aura(Color(0, 0, 0, 0))
	var som_morte: String = {
		RigVoxel.Morte.DESMONTAR: "morte_desmontar", RigVoxel.Morte.EXPLODIR: "morte_estilhacar",
		RigVoxel.Morte.DESMORONAR: "morte_desmoronar", RigVoxel.Morte.DESINTEGRAR: "morte_desintegrar",
	}[rig.estilo_morte]
	Som.tocar(som_morte, rig.position, -1.0)
	ruido = maxf(ruido, 4.0)
	for fx in e.get("fx", {}).values():
		(fx as Node).queue_free()
	rig.tocar(E.MORRER)
	sala.def["mortos"].append(e["indice"])
	sala.inimigos.erase(e)
	if _auto:
		print("[bot] derrotou ", e["nome"])
	if sala.inimigos.is_empty():
		ideias.sala_limpa(rig.position)
		var sala_limpa := sala
		get_tree().create_timer(0.9).timeout.connect(func():
			if sala == sala_limpa and not _morto:
				_avisar_item("Sala limpa")
				Som.tocar("despertar", null, -12.0, 1.6, 0.0))
	if sala.inimigos.is_empty() and sala.def.get("sussurro", "") != "":
		var sussurro: String = sala.def["sussurro"]
		var sala_agora := sala
		get_tree().create_timer(1.6).timeout.connect(func():
			if sala == sala_agora and not _morto:
				_mostrar_titulo("", "“%s”" % sussurro))
	rig.acao_terminou.connect(func(_estado): rig.queue_free())
	_tremor = 0.9
	var n_andar: int = sala.def.get("andar", 1)
	var base_almas := 2
	if CriaturasVoxel.INFO[e["nome"]]["grupo"] in ["Golens", "Entidades"] or e.get("hp_max", 0) >= 12:
		base_almas = 4
	if e.get("chefe", false):
		base_almas = 20
	if e.get("invasor", false):
		base_almas = 40
	if e.get("afixo", "") != "":
		base_almas *= 3
		_soltar_moedas_elite(rig.position, n_andar)
	var qtd_almas := maxi(1, roundi(base_almas * (1.0 + 0.25 * (n_andar - 1)) * (1.0 + _passiva("almas_pct"))))
	_soltar_almas(rig.position, qtd_almas)
	# Moedas (poucas: a economia é apertada).
	var andar_n: int = sala.def.get("andar", 1)
	var qtd := randi_range(1, 3) + andar_n - 1
	if CriaturasVoxel.INFO[e["nome"]]["grupo"] == "Golens":
		qtd += randi_range(4, 8)
	var lugar := rig.position
	get_tree().create_timer(0.5).timeout.connect(func():
		if is_instance_valid(sala):
			sala.largar_moedas(qtd, lugar))
	# Saque: golens sempre deixam algo; os outros às vezes.
	var golem: bool = CriaturasVoxel.INFO[e["nome"]]["grupo"] == "Golens"
	if golem or randf() < 0.3:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		var item := Itens.gerar(rng, sala.def.get("andar", 1), 1 if golem else 0)
		var onde := rig.position
		get_tree().create_timer(0.6).timeout.connect(func():
			if is_instance_valid(sala):
				sala.largar_item(item, onde, 0.3))


func _vida_max() -> int:
	return maxi(3, VIDA_MAX + int(bolsa.stat("vida")) - _vida_sacrificada)


func _curar(qtd: int) -> void:
	if _morto or vida >= _vida_max():
		return
	vida = mini(_vida_max(), vida + qtd)
	_atualizar_vida()
	_explosao(jogador.position + Vector3(0, 0.9, 0), ["abismo"], 0.4)


## Queimando / congelado: dano ao longo do tempo, lentidão e aura colorida.
## Devolve o multiplicador de velocidade do inimigo.
func _estados(e: Dictionary, delta: float) -> float:
	var rig: RigVoxel = e["rig"]
	if not e.has("vel_base"):
		e["vel_base"] = rig.velocidade
		e["fx"] = {}
	var fator := 1.0
	var aura := Color(0, 0, 0, 0)
	var fx: Dictionary = e["fx"]
	if e.get("queima", 0.0) > 0.0:
		e["queima"] -= delta
		e["queima_acum"] = e.get("queima_acum", 0.0) + e["queima_dps"] * delta
		var c: Color = Bolsa.ELEMENTOS["fogo"]["cor"]
		aura = Color(c.r, c.g, c.b, 0.9 + 0.5 * sin(_tempo * 18.0))
		if not fx.has("fogo"):
			fx["fogo"] = _fx("fogo", "queima")
			fx["fogo"].position = Vector3(0, 0.7, 0)
			rig.add_child(fx["fogo"])
		if e["queima_acum"] >= 1.0:
			e["queima_acum"] -= 1.0
			if _combo_ativo("abismo", "fogo") and randf() < 0.35:
				_curar(1)
			_dano_inimigo(e, 1)
			if not sala.inimigos.has(e):
				return 0.0
	elif fx.has("fogo"):
		fx["fogo"].emitting = false
		var velho: Node = fx["fogo"]
		get_tree().create_timer(1.0).timeout.connect(velho.queue_free)
		fx.erase("fogo")
	if e.get("gelo", 0.0) > 0.0:
		e["gelo"] -= delta
		var n: int = e["gelo_nivel"]
		fator = 1.0 / (1.0 + 0.7 * n)
		# nível 3+: fica congelado no primeiro segundo
		if n >= 3 and e["gelo"] > 2.0 + 0.6 * n - 1.0:
			fator = 0.0
		var c: Color = Bolsa.ELEMENTOS["gelo"]["cor"]
		var forca := 1.6 if fator == 0.0 else 0.9
		aura = Color(c.r, c.g, c.b, forca) if aura.a == 0.0 else aura.lerp(Color(c.r, c.g, c.b, forca), 0.5)
		if not fx.has("gelo"):
			fx["gelo"] = _fx("gelo", "queima")
			fx["gelo"].position = Vector3(0, 0.8, 0)
			rig.add_child(fx["gelo"])
	elif fx.has("gelo"):
		fx["gelo"].emitting = false
		var velho: Node = fx["gelo"]
		get_tree().create_timer(1.0).timeout.connect(velho.queue_free)
		fx.erase("gelo")
	rig.velocidade = e["vel_base"] * maxf(0.05, fator)
	if aura.a == 0.0 and e.get("afixo", "") != "" and not e.get("perigo_vis", false):
		var ca: Color = ia.cor_afixo(e)
		aura = Color(ca.r, ca.g, ca.b, 0.55 + 0.25 * sin(_tempo * 4.0 + e.get("indice", 0)))
	if not e.get("perigo_vis", false):
		rig.definir_aura(aura)
	return fator


## Vida zerou. No co-op, com alguém de pé, o explorador só cai (dá para
## carregar até uma fogueira); senão morre de vez.
func _morrer() -> void:
	if ideias.pode_cair():
		ideias.cair()
		return
	_morrer_de_vez()


## O explorador se despedaça; o corpo fica na sala e outro desce pela corda.
func _morrer_de_vez() -> void:
	_morto = true
	if _auto:
		print("[bot] morreu na sala ", sala.def["id"])
	# o Corrompido para de caçar... e volta depois, lembrando de você
	if andar.has("invasor") and andar["invasor"]["estado"] == "cacando":
		andar["invasor"]["estado"] = "nenhum"
		andar["invasor"]["visitadas"] = 0
		_tempo_andar = 0.0
	_recolher_bolsa()
	_carregando = false
	_bebendo = false
	_guardando = false
	agachado = false
	jogador.agachado = false
	jogador.carga = 0.0
	Engine.time_scale = 1.0
	Som.tocar("jogador_morte", null, 0.0, 1.0, 0.0)
	_buffs.clear()
	_caidos.append({"n": explorador_n, "arma": _arma().duplicate(true), "passivas": bolsa.passivas.duplicate()})
	var deixados := bolsa.esvaziar()
	var corpo := {"pos": Vector3(jogador.position.x, 0, jogador.position.z), "itens": deixados, "moedas": moedas, "almas": almas,
		"arma_morto": (_caidos.back()["arma"] as Dictionary).duplicate(true), "n": explorador_n}
	sala.def["corpos"].append(corpo)
	if coop:
		# no co-op a sala não é remontada: o corpo precisa aparecer já
		sala.novo_corpo(corpo)
	moedas = 0
	almas = 0
	_atualizar_moedas()
	_atualizar_bolsa()
	if _inv_aberto:
		_alternar_inventario()
	jogador.tocar(E.MORRER)
	var info := {
		"n": explorador_n, "andar": _numero, "bioma": andar.get("nome", ""), "causa": _ultima_causa,
		"estilo": estilo.duplicate(), "corrompido": andar.has("invasor") and andar["invasor"].has("mente"),
		"estilo_txt": "golpes %d, aparos %d, rolagens %d, frascos %d" % [estilo["ataque"], estilo["aparo"], estilo["rola"], estilo["frasco"]],
	}
	var provocacao := ideias.provocar_morte(_ultima_causa)
	var extra_p := ("\n“%s”" % provocacao) if provocacao != "" else ""
	_hud_epitafio.text = narrador.narrar_morte(info, func(t: String):
		if _hud_epitafio:
			_hud_epitafio.text = t + extra_p) + extra_p
	_hud_epitafio.modulate.a = 0.0
	_hud_epitafio.visible = true
	_hud_epitafio.create_tween().tween_property(_hud_epitafio, "modulate:a", 1.0, 1.6).set_delay(0.6)
	_hud_morte.modulate.a = 0.0
	_hud_morte.visible = true
	var tw_m := _hud_morte.create_tween()
	tw_m.tween_property(_hud_morte, "modulate:a", 1.0, 1.2)
	_mostrar_titulo("", "Seu corpo, sua bolsa e suas almas ficam aqui. A árvore dele se apaga. Outro explorador desce pela corda...")
	await jogador.acao_terminou
	await get_tree().create_timer(3.2).timeout
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.7)
	await tw.finished
	_hud_morte.visible = false
	_hud_epitafio.visible = false
	explorador_n += 1
	arma_ativa = true
	_vida_sacrificada = 0
	_frascos_extra = 0
	_maldito = false
	_nova_arvore()
	jogador.reviver()
	vida = _vida_max()
	frascos = frascos_max()
	postura = 0.0
	cambaleio = 0.0
	_morto = false
	if coop:
		# no co-op o grupo segue junto: o novo explorador desce pela corda aqui mesmo
		jogador.position = sala.ponto_livre() + Vector3(0, 0.2, 0)
		_posicionar_camera(1.0)
		_atualizar_vida()
	else:
		_entrar_sala(andar["inicio"], "")
	create_tween().tween_property(_fade, "color:a", 0.0, 0.8)


# --- HUD ----------------------------------------------------------------------

func _item_com_poder(poder: String) -> Dictionary:
	for slot: String in bolsa.equipado:
		if bolsa.equipado[slot].get("poder", "") == poder:
			return bolsa.equipado[slot]
	for it in bolsa.itens:
		if Bolsa.vai_dentro(it) and it.get("poder", "") == poder:
			return it
	return {}


## Escolhe a interação mais perto (item, baú, corpo, selo) e mostra o aviso.
func _avisos() -> void:
	var texto := ""
	_interacao = Callable()
	_interacao_pos = Vector3.INF
	var item_perto: Dictionary = {}
	if not _morto and not _transicao and not _inv_aberto and not _loja_aberta:
		var melhor := 1.4
		for corpo in sala.corpos_com_bolsa:
			var dist := _dist_chao(corpo["pos"])
			if dist < melhor:
				melhor = dist
				texto = "[E] revirar o corpo do explorador (%d itens)" % (corpo["def"]["itens"] as Array).size()
				_interacao = _revirar_corpo.bind(corpo)
				_interacao_pos = corpo["pos"]
		if sala.mercador_pos != Vector3.INF and _dist_chao(sala.mercador_pos) < 2.0:
			melhor = _dist_chao(sala.mercador_pos)
			texto = "[E] negociar com o mercador"
			_interacao = _abrir_loja
			_interacao_pos = sala.mercador_pos
		for fog: Vector3 in sala.fogueiras:
			if _dist_chao(fog) < minf(melhor, 1.9):
				melhor = _dist_chao(fog)
				if ideias.fogueira_apagada():
					texto = "A fogueira está coberta de cinzas"
					_interacao = Callable()
				else:
					texto = "[E] sentar na fogueira  ·  recuperar vida e fundir gemas"
					_interacao = _sentar.bind(fog)
					_interacao_pos = fog
		for bau in sala.baus:
			var dist := _dist_chao(bau["pos"])
			if dist < melhor:
				melhor = dist
				texto = "[E] abrir o baú"
				_interacao = _abrir_bau.bind(bau)
				_interacao_pos = bau["pos"]
		for entrada in sala.itens_chao:
			var dist := _dist_chao(entrada["pos"])
			if dist < minf(melhor, 1.0):
				melhor = dist
				item_perto = entrada["item"]
				_interacao = _pegar.bind(entrada)
				_interacao_pos = entrada["pos"]
				if Itens.categoria(item_perto) == "gema":
					texto = "Mochila cheia" if bolsa.estoque_cheio() else "[E] guardar a gema na mochila"
				elif Bolsa.vai_dentro(item_perto):
					texto = ("[E] guardar na mochila (bolsa cheia)" if not bolsa.estoque_cheio() else "Bolsa e mochila cheias  ·  [Tab] largar algo") if bolsa.cheia() else "[E] guardar na bolsa"
				else:
					texto = ("Bolsa e mochila cheias" if bolsa.cheia() else "[E] guardar na bolsa (mochila cheia)") if bolsa.estoque_cheio() else "[E] guardar na mochila"
		for ps in sala.paredes_secretas:
			if _dist_chao(sala.pos_porta(ps["dir"])) < 2.6 and texto == "":
				texto = "Um vento frio passa pelas rachaduras...  (golpe pesado, arremesso ou golpe carregado)"
		if sala.evento_tipo != "" and _dist_chao(sala.evento_pos) < minf(melhor, 1.9):
			melhor = _dist_chao(sala.evento_pos)
			texto = {
				"altar": "[E] Altar de sacrifício  ·  dê 3 de vida máxima por um item raro",
				"fonte": "[E] Beber da fonte amaldiçoada  ·  ninguém sabe o que ela faz",
				"prisioneiro": "[E] Soltar o explorador acorrentado",
			}[sala.evento_tipo]
			_interacao = _usar_evento
			_interacao_pos = sala.evento_pos
		if sala.elevador_pos != Vector3.INF and _dist_chao(sala.elevador_pos) < minf(melhor, 1.6):
			melhor = _dist_chao(sala.elevador_pos)
			var ativos: Array = andar.get("elevadores", [])
			if sala.def["tipo"] == "acampamento":
				if ativos.is_empty():
					texto = "Elevador parado  ·  ative a outra ponta, lá no fundo do andar"
				else:
					texto = "[E] Elevador  ·  descer até %s" % andar["salas"][ativos.back()]["titulo"]
					_interacao = _usar_elevador.bind(ativos.back())
					_interacao_pos = sala.elevador_pos
			elif not ativos.has(sala.def["id"]) and ideias.elevador_quebrado():
				texto = "Elevador sem uma engrenagem  ·  ela está em algum lugar do andar"
				_interacao = Callable()
			elif not ativos.has(sala.def["id"]):
				texto = "[E] Ativar o elevador  ·  atalho até o acampamento"
				_interacao = _ativar_elevador
				_interacao_pos = sala.elevador_pos
			else:
				texto = "[E] Subir ao acampamento"
				_interacao = _usar_elevador.bind(_id_acampamento())
				_interacao_pos = sala.elevador_pos
		var extra := ideias.interacao_perto(melhor)
		if not extra.is_empty():
			texto = extra["texto"]
			_interacao = extra["acao"]
			_interacao_pos = extra.get("pos", jogador.position)
		if not _alvo_fatal().is_empty():
			texto = "[Clique] GOLPE FATAL"
		if sala.def["tipo"] == "escada" and _interacao.is_null():
			var lado := "n" if not sala.tem_porta("n") else "o"
			if jogador.position.distance_to(sala.pos_porta(lado)) < 2.6:
				if sala.inimigos.is_empty():
					texto = "[E] romper o selo e descer"
					_interacao = _descer
					_interacao_pos = sala.pos_porta(lado)
				else:
					texto = "O guardião ainda vigia o selo."
	var mao := _mouse_sobre_interacao()
	if mao and texto.begins_with("[E]"):
		texto = "[E / Clique]" + texto.substr(3)
	if mao != _mouse_mao:
		_mouse_mao = mao
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if mao else Input.CURSOR_ARROW)
	_hud_aviso.text = texto
	_painel_colega()
	if not _inv_aberto and not _loja_aberta:
		if item_perto.is_empty():
			item_perto = _item_sob_mouse()
		_mostrar_cartao(item_perto)


var _rotulo_colega: RichTextLabel


## Co-op: mouse em cima do amigo mostra o equipamento dele.
func _painel_colega() -> void:
	var id := 0
	if coop and not _inv_aberto and not _loja_aberta and not _auto:
		id = coop.colega_sob_mouse(_ponto_mouse())
	if id == 0:
		if _rotulo_colega:
			_rotulo_colega.visible = false
		return
	if _rotulo_colega == null:
		var camada := CanvasLayer.new()
		camada.layer = 5
		add_child(camada)
		_rotulo_colega = RichTextLabel.new()
		_rotulo_colega.bbcode_enabled = true
		_rotulo_colega.fit_content = true
		_rotulo_colega.scroll_active = false
		_rotulo_colega.custom_minimum_size = Vector2(360, 0)
		_rotulo_colega.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_rotulo_colega.add_theme_font_size_override("normal_font_size", 16)
		_rotulo_colega.add_theme_font_size_override("bold_font_size", 18)
		var fundo := StyleBoxFlat.new()
		fundo.bg_color = Color(0.03, 0.035, 0.05, 0.9)
		fundo.set_corner_radius_all(5)
		fundo.set_content_margin_all(12)
		_rotulo_colega.add_theme_stylebox_override("normal", fundo)
		camada.add_child(_rotulo_colega)
	_rotulo_colega.text = coop.texto_equipamento(id)
	_rotulo_colega.position = get_viewport().get_mouse_position() + Vector2(24, 16)
	_rotulo_colega.visible = true


## Item no chão embaixo do ponteiro (mostra o cartão dele de qualquer distância).
func _item_sob_mouse() -> Dictionary:
	if _auto or _acao_teste != "" or _morto or _transicao:
		return {}
	var p := _ponto_mouse()
	var melhor := 0.75
	var achado: Dictionary = {}
	for entrada in sala.itens_chao:
		var q: Vector3 = entrada["pos"]
		var d := Vector2(p.x - q.x, p.z - q.z).length()
		if d < melhor:
			melhor = d
			achado = entrada["item"]
	return achado


## O ponteiro está em cima da coisa com que dá para interagir agora?
func _mouse_sobre_interacao() -> bool:
	if _interacao.is_null() or _interacao_pos == Vector3.INF or _auto or _acao_teste != "":
		return false
	var p := _ponto_mouse()
	return Vector2(p.x - _interacao_pos.x, p.z - _interacao_pos.z).length() < 1.1


## Clique em cima de NPC, fogueira, baú, item...: interage em vez de golpear.
func _clique_interagir() -> bool:
	if not _mouse_sobre_interacao() or _transicao or _morto or not _alvo_fatal().is_empty():
		return false
	_interacao.call()
	return true


func _dist_chao(p: Vector3) -> float:
	return Vector2(jogador.position.x - p.x, jogador.position.z - p.z).length()


func _pegar(entrada: Dictionary) -> void:
	var item: Dictionary = entrada["item"]
	var mao := _arma()
	var no_item := entrada["no"] as Node3D
	var origem_voo := no_item.global_position + Vector3(0, 0.35, 0) if is_instance_valid(no_item) else jogador.position
	if Itens.categoria(item) == "consumivel":
		if not bolsa.guardar_cinto(item):
			_avisar_item("O cinto está cheio (%d tipos)" % Bolsa.CINTO)
			Som.ui("nao")
			return
		sala.pegar_item(entrada)
		_voar_item(item, origem_voo)
		Som.tocar("item_pegar", jogador.position, -4.0, 1.2)
		_atualizar_bolsa()
		var idx := -1
		for c in bolsa.cinto:
			if c["base"] == item["base"]:
				idx = bolsa.indice_atalho(c)
		_avisar_item("%s no cinto%s" % [item["nome"], ("  ·  [%d]" % (idx + 1)) if idx >= 0 else "  ·  barra cheia: ponha num atalho pelo inventário"])
		_dica("cinto", "A barra de baixo usa as teclas 1 a 6. No inventário, passe o mouse num item e aperte o número para pôr ali.")
		return
	_voar_item(item, origem_voo)
	# só equipa sozinho se a mão estiver vazia; o resto vai para o inventário
	if Itens.categoria(item) == "arma" and mao.is_empty():
		sala.pegar_item(entrada)
		bolsa.equipado["bolso"] = item
		if not mao.is_empty():
			mao["largado"] = true
			sala.largar_item(mao, jogador.position, 0.9)
		arma_ativa = true
		Som.tocar("equipar", jogador.position, -3.0)
		_avisar_item("Na mão: %s" % item["nome"])
		_atualizar_bolsa()
		return
	if Itens.categoria(item) == "gema":
		if not bolsa.guardar_estoque(item):
			_avisar_item("A mochila está cheia")
			return
		sala.pegar_item(entrada)
		Som.tocar("item_pegar", jogador.position, -2.0, 1.4)
		_avisar_item("%s na mochila  ·  funda numa fogueira" % item["nome"])
		_dica("gema", "Gemas se fundem na arma da mão: sente numa fogueira [E] e escolha a gema.")
	elif Bolsa.vai_dentro(item):
		if bolsa.adicionar(item):
			_avisar_item("%s guardado na bolsa" % item["nome"])
		elif bolsa.guardar_estoque(item):
			_avisar_item("Bolsa cheia: %s foi para a mochila" % item["nome"])
		else:
			_avisar_item("Bolsa e mochila cheias")
			return
		sala.pegar_item(entrada)
		Som.tocar("item_pegar", jogador.position, -4.0)
	else:
		# equipamento (chapéu, amuleto, bolsa, escudo) vai para a mochila;
		# equipa pelo inventário (Tab: arraste ou botão direito)
		if bolsa.guardar_estoque(item):
			_avisar_item("%s na mochila  ·  [Tab] para equipar ou vender depois" % item["nome"])
		elif not bolsa.cheia():
			bolsa.itens.append(item)
			_avisar_item("Mochila cheia: %s foi para a bolsa" % item["nome"])
		else:
			_avisar_item("Bolsa e mochila cheias")
			Som.ui("nao")
			return
		sala.pegar_item(entrada)
		Som.tocar("item_pegar", jogador.position, -4.0)
		_dica("equipar_inv", "Itens vão para a mochila. No inventário [Tab], arraste para o espaço de equipar ou clique com o botão direito.")
	if _auto:
		print("[bot] pegou %s (%s) -> %s" % [item["nome"], Itens.RARIDADES[item["raridade"]]["nome"], bolsa.descricao_golpe()])
	var cor_el := bolsa.elementos()
	_explosao(item["pos"] if item.has("pos") else jogador.position + Vector3(0, 0.5, 0), cor_el if not cor_el.is_empty() else ["fogo"], 0.4)
	if bolsa.carrega(item):
		bolsa.auto_atalho(item)
	_atualizar_bolsa()


func _abrir_bau(bau: Dictionary) -> void:
	if bau["def"].get("mimico", false):
		_despertar_mimico(bau)
		return
	var itens := sala.abrir_bau(bau)
	for it in itens:
		sala.largar_item(it, bau["pos"], 1.0)
	sala.largar_moedas(randi_range(4, 10) + 2 * sala.def.get("andar", 1), bau["pos"])
	if bau["def"].get("almas", 0) > 0:
		var qtd_almas: int = bau["def"]["almas"]
		bau["def"]["almas"] = 0
		_soltar_almas(bau["pos"] + Vector3(0, 0.6, 0), qtd_almas)
		flutuante(bau["pos"] + Vector3(0, 1.6, 0), "+%d almas" % qtd_almas, Color("#c9a0ff"))
	_explosao(bau["pos"] + Vector3(0, 0.6, 0), ["fogo"], 0.7)
	Som.tocar("bau", bau["pos"], -2.0)
	_avisar_item("O baú range e se abre: %d itens" % itens.size())
	if _auto:
		print("[bot] abriu um baú: ", itens.map(func(i): return i["nome"]))


func _despertar_mimico(bau: Dictionary) -> void:
	bau["def"]["mimico"] = false
	bau["def"]["aberto"] = true
	sala.baus.erase(bau)
	if is_instance_valid(bau["no"]):
		(bau["no"] as Node).queue_free()
	if bau["luz"] != null and is_instance_valid(bau["luz"]):
		(bau["luz"] as Node).queue_free()
	var e := invocar("mimico", bau["pos"])
	(e["rig"] as RigVoxel).position = Vector3(bau["pos"].x, 0.2, bau["pos"].z)
	e["espolio"] = bau["def"].get("bonus", 1) + 1
	e["recarga"] = 0.2
	Som.tocar("perigo", bau["pos"], 0.0)
	Som.tocar("goblin", bau["pos"], 0.0, 0.5)
	tremer(0.6)
	flutuante(bau["pos"] + Vector3(0, 1.8, 0), "É UM MÍMICO!", Color(1, 0.6, 0.2))
	_andar((jogador.position - bau["pos"]).normalized() * 0.6)


## Os itens do corpo se espalham no chão para você escolher.
func _revirar_corpo(corpo: Dictionary) -> void:
	var moedas_corpo: int = corpo["def"].get("moedas", 0)
	corpo["def"]["moedas"] = 0
	var almas_corpo: int = corpo["def"].get("almas", 0)
	corpo["def"]["almas"] = 0
	if almas_corpo > 0:
		_soltar_almas(corpo["pos"], almas_corpo)
	var itens := sala.esvaziar_corpo(corpo)
	for it: Dictionary in itens:
		it.erase("largado")
		sala.largar_item(it, corpo["pos"], 1.0)
	sala.largar_moedas(moedas_corpo, corpo["pos"])
	_avisar_item("Você revira a bolsa do explorador caído")
	Som.tocar("item_pegar", corpo["pos"], -4.0, 0.8)
	if _auto:
		print("[bot] revirou um corpo: %d itens" % itens.size())


func _avisar_item(texto: String) -> void:
	_hud_item.text = texto
	_hud_item.modulate.a = 1.0
	var tw := _hud_item.create_tween()
	tw.tween_interval(2.5)
	tw.tween_property(_hud_item, "modulate:a", 0.0, 1.0)


## Mostra uma dica uma única vez por sessão.
func _dica(chave: String, texto: String) -> void:
	if _dicas_vistas.has(chave) or not _captura.is_empty() and _acao_teste == "":
		return
	_dicas_vistas[chave] = true
	_hud_dica.text = texto
	_hud_dica.modulate.a = 0.0
	var tw := _hud_dica.create_tween()
	tw.tween_property(_hud_dica, "modulate:a", 1.0, 0.4)
	tw.tween_interval(6.0)
	tw.tween_property(_hud_dica, "modulate:a", 0.0, 1.2)


## Cartão com nome, raridade, stats, comparação e história do item.
func _mostrar_cartao(item: Dictionary, titulo_extra := "") -> void:
	if item.is_empty():
		_cartao.visible = false
		return
	_cartao.visible = true
	_cartao_icone.texture = Icones.de(item)
	var cor := Itens.cor_raridade(item["raridade"])
	var est := _cartao.get_theme_stylebox("panel") as StyleBoxFlat
	est.border_color = Color(cor.r, cor.g, cor.b, 0.85)
	est.bg_color = Color(0.02 + cor.r * 0.05, 0.025 + cor.g * 0.05, 0.04 + cor.b * 0.05, 0.96)
	est.shadow_color = Color(cor.r, cor.g, cor.b, 0.22)
	var hc := cor.to_html(false)
	var cat := Itens.categoria(item)
	var t := ""
	if titulo_extra != "":
		t += "[font_size=12][color=#7d8696]%s[/color][/font_size]\n" % titulo_extra.to_upper()
	t += "[font_size=24][color=#%s]%s[/color][/font_size]\n" % [hc, item["nome"]]
	t += "[font_size=14][color=#%s]%s[/color][color=#7d8696]  ·  %s[/color][/font_size]\n" % [hc, Itens.RARIDADES[item["raridade"]]["nome"], Itens.nome_categoria(item)]
	var at := bolsa.indice_atalho(item)
	if at >= 0:
		t += "[font_size=13][color=#f0a050]◆ atalho [%d][/color][/font_size]\n" % (at + 1)
	t += "[color=#ffffff1e]──────────────────────[/color]\n"
	# com quem comparar: arma da mão ou o que está no mesmo espaço
	var atual: Dictionary = {}
	if cat == "arma":
		atual = bolsa.equipado["bolso"]
	elif bolsa.equipado.has(cat):
		atual = bolsa.equipado[cat]
	var comparar := not atual.is_empty() and not is_same(atual, item) and cat not in ["consumivel", "gema", "essencia"]
	var linhas := Itens.linhas(item)
	var n_stats := 0
	if cat not in ["consumivel", "gema"]:
		for k: String in Itens.STATS_NOMES:
			if not item["stats"].has(k):
				continue
			n_stats += 1
			var v: float = item["stats"][k]
			var txt := _valor_stat(k, v)
			var linha := "[color=%s]%s[/color] [color=#c9c3b4]%s[/color]" % ["#9fe39a" if v >= 0 else "#ff7a6a", txt, Itens.STATS_NOMES[k]]
			if comparar:
				var dif: float = v - float(atual["stats"].get(k, 0.0))
				if absf(dif) > 0.001:
					linha += "  [font_size=13][color=%s]%s %s[/color][/font_size]" % ["#5fe35f" if dif > 0 else "#ff6a5a", "▲" if dif > 0 else "▼", _valor_stat(k, absf(dif)).trim_prefix("+")]
			t += linha + "\n"
		if comparar:
			for k: String in atual["stats"]:
				if not item["stats"].has(k) and Itens.STATS_NOMES.has(k):
					t += "[color=#6b6f78]—  %s[/color]  [font_size=13][color=#ff6a5a]▼ %s[/color][/font_size]\n" % [Itens.STATS_NOMES[k], _valor_stat(k, absf(float(atual["stats"][k]))).trim_prefix("+")]
	for i in range(n_stats, linhas.size()):
		t += "[color=#d8c8f0]%s[/color]\n" % linhas[i]
	if comparar:
		var dif_p := Itens.poder(item) - Itens.poder(atual)
		t += "[font_size=14][color=%s]%s que %s[/color][/font_size]\n" % ["#5fe35f" if dif_p > 0 else "#ff6a5a", "No geral, melhor" if dif_p > 0 else "No geral, pior", atual["nome"]]
	elif atual.is_empty() and cat not in ["consumivel", "gema", "essencia", "arma"]:
		t += "[font_size=14][color=#5fe35f]Espaço vazio: vale equipar[/color][/font_size]\n"
	if item.get("texto", "") != "":
		t += "[i][color=#8f97a6]\"%s\"[/color][/i]\n" % item["texto"]
	t += "[color=#d4a94a]◆ vale ~%d moedas[/color]" % item["preco"]
	if _inv_aberto and not _sentado:
		t += "\n[font_size=12][color=#6b7280]E usar/equipar · 1-6 atalho · X largar[/color][/font_size]"
	_cartao_texto.text = t
	_cartao.reset_size()


func _valor_stat(k: String, v: float) -> String:
	if k in Itens.PERCENTUAIS:
		return "%+d%%" % roundi(v * 100.0)
	if k == "capacidade":
		return "%d" % int(v)
	if is_equal_approx(v, roundf(v)):
		return "%+d" % int(v)
	return "%+.1f" % v


## Com um painel aberto, o cartão fica colado no item sob o mouse/seleção.
func _seguir_cartao() -> void:
	var r: Rect2 = _painel.rect_selecionado()
	if r.size == Vector2.ZERO:
		return
	var tela := get_viewport().get_visible_rect().size
	_cartao.set_anchors_preset(Control.PRESET_TOP_LEFT)
	var tam := _cartao.get_combined_minimum_size()
	_cartao.size = tam
	var x := r.end.x + 14.0
	if x + tam.x > tela.x - 8.0:
		x = r.position.x - tam.x - 14.0
	var y := clampf(r.position.y - 12.0, 8.0, maxf(8.0, tela.y - tam.y - 8.0))
	_cartao.position = Vector2(maxf(8.0, x), y)


## Cartão: canto de baixo à direita (item no chão) ou ao lado do painel aberto.
func _posicionar_cartao(com_painel: bool) -> void:
	if com_painel:
		_ancorar(_cartao, Control.PRESET_TOP_RIGHT, -520, 250, -24, 260)
		_cartao.grow_vertical = Control.GROW_DIRECTION_END
	else:
		_ancorar(_cartao, Control.PRESET_BOTTOM_RIGHT, -500, -70, -24, -60)
		_cartao.grow_vertical = Control.GROW_DIRECTION_BEGIN


# --- Loja do mercador -------------------------------------------------------------

const FALAS_MERCADOR := [
	"Ouro primeiro. Conversa depois.",
	"Tudo isso veio de gente que não voltou.",
	"Não pergunte de onde. Pergunte quanto.",
	"Lá embaixo ninguém aceita fiado.",
]


var _fala_loja := ""


func _abrir_loja() -> void:
	_loja_aberta = true
	_painel.marca_de = Callable()
	_painel.arrastavel = false
	_painel.tam_slot = 66
	_ancorar(_painel, Control.PRESET_TOP_LEFT, 40, 128, 680, 138)
	_painel.visible = true
	_posicionar_cartao(true)
	_painel.selecionar(0, 0)
	Som.ui("abrir")
	_desenhar_loja(FALAS_MERCADOR[randi() % FALAS_MERCADOR.size()])


func _fechar_loja() -> void:
	_loja_aberta = false
	_painel.visible = false
	_posicionar_cartao(false)
	_mostrar_cartao({})
	Som.ui("fechar")


func _preco_venda(item: Dictionary) -> int:
	return maxi(1, int(item["preco"] * 0.35))


func _desenhar_loja(fala := "") -> void:
	if fala != "":
		_fala_loja = fala
	var loja := sala.loja()
	var precos_c: Array = []
	for it in loja:
		precos_c.append([int(it["preco"]), int(it["preco"]) <= moedas])
	var precos_v: Array = []
	for it in bolsa.itens:
		precos_v.append([_preco_venda(it), true])
	var precos_m: Array = []
	for it in bolsa.estoque:
		precos_m.append([_preco_venda(it), true])
	var sub := "[i][color=#9aa3b2]\"%s\"[/color][/i]\n[color=#ffd36b]◆ %d moedas[/color]" % [_fala_loja, moedas]
	_painel.montar("Mercador", sub, [
		{"titulo": "À VENDA  ·  clique (ou E) para comprar", "itens": loja, "precos": precos_c, "colunas": 5},
		{"titulo": "SUA BOLSA  ·  clique (ou E) para vender por 35%", "itens": bolsa.itens.duplicate(), "precos": precos_v, "colunas": 6, "vagas": bolsa.capacidade()},
		{"titulo": "SUA MOCHILA  ·  clique (ou E) para vender", "itens": bolsa.estoque.duplicate(), "precos": precos_m, "colunas": 6},
	], "[color=#7d8696]Setas ou mouse escolhem · E/clique negocia · Esc sai[/color]")
	_mostrar_cartao(_painel.item_selecionado(), "comprar" if _painel.sel_secao == 0 else "vender")


func _negociar() -> void:
	var it := _painel.item_selecionado()
	if it.is_empty():
		return
	if _painel.sel_secao >= 1:
		bolsa.remover(it)
		moedas += _preco_venda(it)
		Som.tocar("moeda", null, -4.0)
		_avisar_item("Vendido: +%d moedas" % _preco_venda(it))
	else:
		var preco: int = it["preco"]
		if preco > moedas:
			Som.ui("nao")
			_desenhar_loja("Volte quando tiver ouro de verdade.")
			return
		if Itens.categoria(it) == "consumivel":
			if not bolsa.guardar_cinto(it):
				Som.ui("nao")
				_desenhar_loja("Seu cinto está cheio. Use alguma coisa antes.")
				return
		elif Bolsa.vai_dentro(it):
			if not bolsa.adicionar(it):
				Som.ui("nao")
				_desenhar_loja("Sua bolsa está cheia. Venda algo antes.")
				return
		else:
			var troca := bolsa.equipar(it)
			var antigo: Dictionary = troca["antigo"]
			if not antigo.is_empty() and not (antigo["base"] == "saco_lona" and antigo["raridade"] == 0):
				antigo["largado"] = true
				sala.largar_item(antigo, jogador.position, 0.9)
			for sobra: Dictionary in troca["sobra"]:
				sala.largar_item(sobra, jogador.position, 1.0)
		moedas -= preco
		sala.loja().erase(it)
		Som.tocar("comprar", null, -3.0)
		_avisar_item("Comprado: %s" % it["nome"])
	_atualizar_moedas()
	_atualizar_bolsa()
	_desenhar_loja("Bom negócio. Para mim.")


# --- Inventário (Tab) -----------------------------------------------------------

const SLOTS := ["bolsa", "capacete", "amuleto", "bolso", "escudo"]
const NOMES_SLOT := {"bolsa": "Bolsa", "capacete": "Cabeça", "amuleto": "Pescoço", "bolso": "Mão", "escudo": "Escudo"}


func _alternar_inventario() -> void:
	_inv_aberto = not _inv_aberto and not _morto
	_painel.visible = _inv_aberto
	_retrato_inv.visible = _inv_aberto and not _sentado
	_painel.arrastavel = _inv_aberto and not _sentado
	if _inv_aberto:
		_painel.tam_slot = 70
		_painel.marca_de = func(it: Dictionary) -> String:
			var i := bolsa.indice_atalho(it)
			return str(i + 1) if i >= 0 else ""
		if _sentado:
			_ancorar(_painel, Control.PRESET_TOP_LEFT, 40, 128, 680, 138)
		else:
			_ancorar(_painel, Control.PRESET_TOP_LEFT, 530, 128, 1150, 138)
	_posicionar_cartao(_inv_aberto)
	Som.ui("abrir" if _inv_aberto else "fechar")
	if _inv_aberto:
		_painel.selecionar(1 if not bolsa.itens.is_empty() else 0, 0)
		_desenhar_inventario()
	else:
		_mostrar_cartao({})
		if _sentado:
			_sentado = false
			agachado = false
			jogador.agachado = false


func _desenhar_inventario() -> void:
	if not _inv_aberto:
		return
	var equip: Array = []
	var rotulos: Array = []
	for slot: String in SLOTS:
		equip.append(bolsa.equipado[slot])
		rotulos.append(NOMES_SLOT[slot])
	var dentro := bolsa.itens.duplicate()
	var rodape := "[color=#e9dfc8]%s[/color]\n" % bolsa.descricao_golpe()
	rodape += "[color=#9aa3b2]vida %d · defesa %d · luz %d · crítico %d%% · alcance %.1f[/color]\n" % [
		_vida_max(), int(bolsa.stat("defesa")), int(bolsa.stat("luz")),
		roundi(bolsa.stat("critico") * 100.0), 2.0 + bolsa.stat("alcance")]
	rodape += "[color=#7d8696]Setas ou mouse escolhem · Q pôr/tirar da mão · X largar · Tab fecha[/color]"
	if _sentado:
		_desenhar_fogueira()
		return
	rodape = "[color=#e9dfc8]%s[/color]\n" % bolsa.descricao_golpe()
	rodape += "[color=#7d8696]Arraste com o mouse entre bolsa, mochila e equipamento (solte fora para largar) · botão direito ou E usa/equipa · 1-6 atalho · O organizar · Tab fecha[/color]"
	var titulo_dentro := "DENTRO DA BOLSA  %d/%d  ·  entra no golpe" % [bolsa.itens.size(), bolsa.capacidade()]
	if bolsa.itens.is_empty():
		titulo_dentro = "DENTRO DA BOLSA  0/%d  ·  vazia: o golpe é só peso" % bolsa.capacidade()
	_painel.montar("Inventário", "", [
		{"titulo": "EQUIPADO", "itens": equip, "rotulos": rotulos, "colunas": 5},
		{"titulo": titulo_dentro, "itens": dentro, "colunas": 7, "vagas": bolsa.capacidade()},
		{"titulo": "MOCHILA  %d/%d  ·  reserva (o que for vender, gemas, extras)" % [bolsa.estoque.size(), Bolsa.ESTOQUE], "itens": bolsa.estoque.duplicate(), "colunas": 7, "vagas": Bolsa.ESTOQUE},
	], rodape)
	var stats := "[color=#9aa3b2]vida [color=#f3e9d2]%d[/color] · defesa [color=#f3e9d2]%d[/color] · luz [color=#f3e9d2]%d[/color]\ncrítico [color=#f3e9d2]%d%%[/color] · alcance [color=#f3e9d2]%.1f[/color] · almas [color=#c9a0ff]%d[/color][/color]" % [
		_vida_max(), int(bolsa.stat("defesa")), int(bolsa.stat("luz")), roundi(bolsa.stat("critico") * 100.0), 2.0 + bolsa.stat("alcance"), almas]
	_retrato_inv.atualizar(bolsa, "Explorador nº %d" % explorador_n, stats)
	_mostrar_cartao(_painel.item_selecionado())


## E no inventário: equipa/usa o item escolhido (da mochila ou da bolsa).
func _usar_selecionado() -> void:
	var it := _painel.item_selecionado()
	if it.is_empty():
		return
	var cat := Itens.categoria(it)
	if bolsa.estoque.has(it):
		match cat:
			"arma":
				bolsa.estoque.erase(it)
				var antiga: Dictionary = bolsa.equipado["bolso"]
				bolsa.equipado["bolso"] = it
				if not antiga.is_empty():
					bolsa.estoque.append(antiga)
				arma_ativa = true
				_avisar_item("Na mão: %s" % it["nome"])
			"essencia":
				var r := bolsa.transferir(it)
				_avisar_item(r if r != "" else "%s na bolsa" % it["nome"])
			"gema":
				_avisar_item("Sente numa fogueira para fundir gemas")
				return
			_:
				bolsa.estoque.erase(it)
				var troca := bolsa.equipar(it)
				var antigo: Dictionary = troca["antigo"]
				if not antigo.is_empty() and not (antigo["base"] == "saco_lona" and antigo["raridade"] == 0):
					if not bolsa.guardar_estoque(antigo):
						sala.largar_item(antigo, jogador.position, 0.9)
				for sobra: Dictionary in troca["sobra"]:
					if not bolsa.guardar_estoque(sobra):
						sala.largar_item(sobra, jogador.position, 1.0)
				_avisar_item("Equipado: %s" % it["nome"])
		Som.tocar("equipar", jogador.position, -3.0)
	elif bolsa.itens.has(it):
		var r := bolsa.transferir(it)
		_avisar_item(r if r != "" else "%s foi para a mochila" % it["nome"])
	else:
		# equipado: desequipa para a mochila
		if it == bolsa.equipado["bolso"]:
			if bolsa.guardar_estoque(it):
				bolsa.equipado["bolso"] = {}
		elif cat != "bolsa" and bolsa.guardar_estoque(it):
			bolsa.equipado[cat] = {}
		else:
			_avisar_item("Não dá para tirar isso agora")
			return
	_atualizar_bolsa()
	_desenhar_inventario()


## Arrastar com o mouse: seções 0 = equipado, 1 = bolsa, 2 = mochila.
func _arrastar_inv(ds: int, di: int, ps: int, pi: int) -> void:
	if not _inv_aberto or _sentado or _loja_aberta:
		return
	var de_itens: Array = _painel.secoes[ds].get("itens", [])
	if di >= de_itens.size() or (de_itens[di] as Dictionary).is_empty():
		return
	var it: Dictionary = de_itens[di]
	var msg := ""
	if ds == 0 and ps == 0:
		return
	elif ds != 0 and ps != 0:
		msg = _mover_entre(it, ds, ps, pi)
	elif ps == 0:
		msg = _equipar_de(it, ds, SLOTS[pi])
	else:
		msg = _desequipar_para(SLOTS[di], ps, pi)
	if msg != "":
		_avisar_item(msg)
		Som.ui("nao")
	else:
		Som.ui("mover")
	_atualizar_bolsa()
	_desenhar_inventario()
	if msg == "":
		_painel.selecionar(ps, pi)


func _lista_inv(s: int) -> Array[Dictionary]:
	return bolsa.itens if s == 1 else bolsa.estoque


func _cabe_inv(s: int) -> bool:
	return not bolsa.cheia() if s == 1 else not bolsa.estoque_cheio()


func _mover_entre(it: Dictionary, ds: int, ps: int, pi: int) -> String:
	var de := _lista_inv(ds)
	var para := _lista_inv(ps)
	if ds == ps:
		var alvo := mini(pi, para.size() - 1)
		de.erase(it)
		de.insert(alvo, it)
		return ""
	if _cabe_inv(ps):
		de.erase(it)
		para.insert(mini(pi, para.size()), it)
		return ""
	if pi < para.size():
		# cheio: troca de lugar com o item de lá
		var outro: Dictionary = para[pi]
		var i_de := de.find(it)
		de[i_de] = outro
		para[pi] = it
		return ""
	return "A bolsa está cheia" if ps == 1 else "A mochila está cheia"


func _slot_do_item(it: Dictionary) -> String:
	var cat := Itens.categoria(it)
	return "bolso" if cat == "arma" else cat


func _equipar_de(it: Dictionary, ds: int, slot: String) -> String:
	if _slot_do_item(it) != slot:
		return "Isso não vai nesse espaço (%s)" % NOMES_SLOT[slot]
	var de := _lista_inv(ds)
	var pos := de.find(it)
	de.erase(it)
	var antigo: Dictionary = bolsa.equipado[slot]
	var sobras: Array[Dictionary] = []
	if slot == "bolso":
		bolsa.equipado["bolso"] = it
		arma_ativa = true
	else:
		var troca := bolsa.equipar(it)
		sobras = troca["sobra"]
	if not antigo.is_empty() and not (antigo["base"] == "saco_lona" and antigo["raridade"] == 0):
		de.insert(clampi(pos, 0, de.size()), antigo)
	for s: Dictionary in sobras:
		if not bolsa.guardar_estoque(s):
			s["largado"] = true
			sala.largar_item(s, jogador.position, 1.0)
	Som.tocar("equipar", jogador.position, -3.0)
	return ""


func _desequipar_para(slot: String, ps: int, pi: int) -> String:
	var it: Dictionary = bolsa.equipado[slot]
	if slot == "bolsa":
		return "Sem bolsa não dá para lutar: arraste outra bolsa para cá"
	var para := _lista_inv(ps)
	if _cabe_inv(ps):
		para.insert(mini(pi, para.size()), it)
		bolsa.equipado[slot] = {}
		return ""
	if pi < para.size() and _slot_do_item(para[pi]) == slot:
		var outro: Dictionary = para[pi]
		para[pi] = it
		bolsa.equipado[slot] = outro
		return ""
	return "A bolsa está cheia" if ps == 1 else "A mochila está cheia"


func _transferir_selecionado() -> void:
	var it := _painel.item_selecionado()
	if it.is_empty():
		return
	var r := bolsa.transferir(it)
	if r != "":
		_avisar_item(r)
		Som.ui("nao")
		return
	Som.ui("mover")
	_atualizar_bolsa()
	_desenhar_inventario()


func _organizar() -> void:
	bolsa.organizar()
	Som.ui("mover")
	_avisar_item("Bolsa e mochila organizadas")
	_atualizar_bolsa()
	_desenhar_inventario()


## Q no inventário: arma da bolsa vai para o bolso (ou volta do bolso).
func _bolso_selecionado() -> void:
	var it := _painel.item_selecionado()
	if it.is_empty():
		return
	if bolsa.equipado["bolso"] == it:
		if not bolsa.tirar_do_bolso():
			_avisar_item("A bolsa está cheia")
	elif bolsa.itens.has(it) and Itens.categoria(it) == "arma":
		bolsa.por_no_bolso(it)
		arma_ativa = true
		_avisar_item("Na mão: %s" % it["nome"])
	elif bolsa.estoque.has(it) and Itens.categoria(it) == "arma":
		_usar_selecionado()
		return
	else:
		_avisar_item("Só armas vão na mão")
		return
	_atualizar_bolsa()
	_desenhar_inventario()


func _largar_selecionado() -> void:
	var it := _painel.item_selecionado()
	if it.is_empty():
		return
	if bolsa.itens.has(it) or bolsa.estoque.has(it):
		bolsa.remover(it)
	elif bolsa.equipado["bolso"] == it:
		bolsa.equipado["bolso"] = {}
	else:
		var slot := Itens.categoria(it)
		if slot == "bolsa":
			if it["base"] == "saco_lona" and it["raridade"] == 0:
				_avisar_item("Sem bolsa não dá para lutar")
				return
			var troca := bolsa.equipar(Itens.saco_inicial())
			for sobra: Dictionary in troca["sobra"]:
				sala.largar_item(sobra, jogador.position, 1.0)
		else:
			bolsa.equipado[slot] = {}
	it["largado"] = true
	sala.largar_item(it, jogador.position, 0.9)
	Som.tocar("item_pegar", jogador.position, -6.0, 0.7)
	_atualizar_bolsa()
	_desenhar_inventario()


# --- Bolsa: brilho, partículas e explosões ------------------------------------

## Atualiza a aura da bolsa, a luz, as partículas e o HUD conforme os itens.
func _atualizar_bolsa() -> void:
	bolsa.arrumar_atalhos()
	var cor := bolsa.cor_aura()
	jogador.definir_aura(Color(cor.r, cor.g, cor.b, cor.a * 0.4), ["bolsa"])
	_luz_bolsa.light_color = Color(cor.r, cor.g, cor.b)
	_luz_bolsa.light_energy = cor.a * 1.8
	var no := jogador.no_parte("bolsa")
	for el: String in Bolsa.ELEMENTOS:
		var n := bolsa.nivel(el)
		if n > 0 and not _fx_bolsa.has(el):
			_fx_bolsa[el] = _fx(el, "aura")
			_fx_bolsa[el].position = CENTRO_BOLSA
			no.add_child(_fx_bolsa[el])
		elif n == 0 and _fx_bolsa.has(el):
			_fx_bolsa[el].queue_free()
			_fx_bolsa.erase(el)
		if n > 0:
			(_fx_bolsa[el] as CPUParticles3D).amount = 10 + 8 * n
	_atualizar_equipamento()
	# HUD
	for i in _hud_slots.get_child_count():
		var slot := _hud_slots.get_child(i) as PanelContainer
		var icone := slot.get_child(0) as TextureRect
		slot.visible = i < bolsa.capacidade()
		var estilo := slot.get_theme_stylebox("panel") as StyleBoxFlat
		if i < bolsa.itens.size():
			var it: Dictionary = bolsa.itens[i]
			var c := Itens.cor_raridade(it["raridade"])
			icone.texture = Icones.de(it)
			estilo.border_color = c
			estilo.bg_color = Color(c.r * 0.18, c.g * 0.18, c.b * 0.18, 0.85)
		else:
			icone.texture = null
			estilo.border_color = Color(1, 1, 1, 0.15)
			estilo.bg_color = Color(0, 0, 0, 0.45)
	var arma: Dictionary = bolsa.equipado["bolso"]
	if _usando_arma():
		_hud_golpe.text = "%s%s" % [arma["nome"], "  ·  [Q] lutar com a bolsa" if jogador.bolsa_na_mao else "  ·  a bolsa está no chão"]
		_hud_arma_icone.texture = Icones.de(arma)
	elif jogador.bolsa_na_mao:
		_hud_golpe.text = "BOLSA  ·  " + bolsa.descricao_golpe() + (("  ·  [Q] " + arma["nome"]) if not arma.is_empty() else "")
		_hud_arma_icone.texture = Icones.de(bolsa.equipado["bolsa"])
	else:
		_hud_golpe.text = "NO SOCO  ·  pegue a bolsa de volta"
		_hud_arma_icone.texture = null
	vida = mini(vida, _vida_max())
	_atualizar_vida()
	_minimapa.revelar = bolsa.tem_poder("revela_mapa")
	if andar:
		_minimapa.atualizar(andar, sala.def["id"] if sala else 0)


## Mostra o equipamento no explorador: armas saindo da bolsa, capacete,
## amuleto no peito, bolsa maior e tingida, lanterna do capacete.
func _atualizar_equipamento() -> void:
	for no in _visuais_equip:
		no.queue_free()
	_visuais_equip.clear()
	var no_bolsa := jogador.no_parte("bolsa")
	var armas: Array[Dictionary] = []
	for it in bolsa.itens:
		if Itens.categoria(it) == "arma":
			armas.append(it)
	for i in mini(armas.size(), 6):
		var mi := MeshInstance3D.new()
		mi.mesh = ModelosItens.malha(armas[i])
		var leque := (i - (mini(armas.size(), 6) - 1) * 0.5) * 0.45
		mi.position = CENTRO_BOLSA + Vector3(leque * 0.35, -0.05, -0.05)
		mi.rotation = Vector3(-0.55, 0, -leque)
		mi.scale = Vector3.ONE * 0.85
		no_bolsa.add_child(mi)
		_visuais_equip.append(mi)
	var b: Dictionary = bolsa.equipado["bolsa"]
	jogador.escala_partes["bolsa"] = 0.8 + 0.05 * bolsa.capacidade()
	var tinta := Color(0, 0, 0, 0)
	if b["material"] != "lona" and Itens.TECIDOS.has(b["material"]):
		var c: Color = Itens.TECIDOS[b["material"]]["cor"]
		tinta = Color(c.r, c.g, c.b, 0.75)
	jogador.definir_tinta(tinta, ["bolsa"])
	var cap: Dictionary = bolsa.equipado["capacete"]
	if not cap.is_empty():
		var mi := MeshInstance3D.new()
		mi.mesh = ModelosItens.malha(cap)
		mi.scale = Vector3.ONE * 0.78
		mi.position = Vector3(0, -0.06, 0.48) if cap["base"] == "mascara_visor" else Vector3(0, 0.3, 0.0)
		jogador.no_parte("cabeca").add_child(mi)
		_visuais_equip.append(mi)
		if cap["base"] == "capacete_minerador" or bolsa.stat("luz") >= 3.0:
			var farol := SpotLight3D.new()
			farol.light_color = Color("#fff1c8")
			farol.light_energy = 2.0 + bolsa.stat("luz") * 0.8
			farol.spot_range = 6.0 + bolsa.stat("luz")
			farol.spot_angle = 32.0
			farol.shadow_enabled = true
			farol.position = Vector3(0, 0.6, 0.7)
			farol.rotation_degrees = Vector3(-25, 180, 0)
			jogador.no_parte("cabeca").add_child(farol)
			_visuais_equip.append(farol)
	var bolso: Dictionary = bolsa.equipado["bolso"]
	_malha_arma = null
	jogador.arma = ""
	jogador.duas_maos = false
	if _usando_arma():
		jogador.arma = bolso["base"] if bolso["base"] in ["arco", "besta"] else "corpo"
		jogador.duas_maos = _duas_maos()
	if not bolso.is_empty():
		_malha_arma = ModelosItens.prender(jogador, bolso, _usando_arma())
		_visuais_equip.append(_malha_arma)
	_malha_escudo = null
	_escudo_no_braco = false
	jogador.escudo_braco = false
	if not _escudo().is_empty():
		_escudo_no_braco = _escudo_ativo()
		_malha_escudo = ModelosItens.prender_escudo(jogador, _escudo(), _escudo_no_braco)
		_visuais_equip.append(_malha_escudo)
	var amu: Dictionary = bolsa.equipado["amuleto"]
	if not amu.is_empty():
		var mi := MeshInstance3D.new()
		mi.mesh = ModelosItens.malha(amu)
		mi.scale = Vector3.ONE * 0.3
		mi.position = Vector3(0, 0.05, 0.24)
		jogador.no_parte("tronco").add_child(mi)
		_visuais_equip.append(mi)
	# a lanterna do explorador cresce com a luz
	var lanterna := jogador.get_node_or_null("Lanterna") as OmniLight3D
	if lanterna:
		lanterna.omni_range = 3.5 + bolsa.stat("luz") * 0.8
		lanterna.light_energy = 1.0 + bolsa.stat("luz") * 0.25


## A bolsa pulsa; logo após um golpe dá um clarão.
func _animar_bolsa(delta: float) -> void:
	_brilho_golpe = move_toward(_brilho_golpe, 0.0, delta * 3.0)
	var cor := bolsa.cor_aura()
	if cor.a == 0.0:
		return
	var pulso := 1.0 + 0.2 * sin(_tempo * 5.0) + 2.5 * _brilho_golpe
	jogador.definir_aura(Color(cor.r, cor.g, cor.b, cor.a * 0.4 * pulso), ["bolsa"])
	_luz_bolsa.light_energy = cor.a * 1.8 * pulso


## Partículas de cubinhos por elemento. modo: "aura" (bolsa), "queima"
## (inimigo afetado) ou "explosao" (golpe; some sozinha).
func _fx(elemento: String, modo: String, forca := 1.0) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var cubo := BoxMesh.new()
	cubo.size = Vector3.ONE * (0.08 if modo == "explosao" else 0.05)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cubo.material = mat
	p.mesh = cubo
	var grad := Gradient.new()
	var subir := 0.0
	match elemento:
		"fogo":
			grad.colors = PackedColorArray([Color(4.0, 2.4, 0.8), Color(3.0, 0.8, 0.15), Color(0.4, 0.05, 0.0, 0.0)])
			subir = 2.5
		"gelo":
			grad.colors = PackedColorArray([Color(3.0, 3.6, 4.0), Color(0.8, 2.4, 3.2), Color(0.5, 1.2, 2.0, 0.0)])
			subir = -1.2
		"meteoro":
			grad.colors = PackedColorArray([Color(4.0, 1.8, 0.6), Color(2.6, 0.3, 0.15), Color(0.12, 0.1, 0.1, 0.0)])
			subir = -4.0
		"poeira":
			grad.colors = PackedColorArray([Color(1.6, 1.7, 1.9), Color(0.8, 0.9, 1.0, 0.7), Color(0.5, 0.55, 0.6, 0.0)])
			subir = -1.0
		"agua":
			grad.colors = PackedColorArray([Color(1.6, 3.4, 3.4), Color(0.3, 1.6, 1.8), Color(0.1, 0.4, 0.5, 0.0)])
			subir = -3.0
		"esporo":
			grad.colors = PackedColorArray([Color(2.6, 2.0, 3.6), Color(1.2, 0.9, 2.0, 0.8), Color(0.5, 0.4, 0.8, 0.0)])
			subir = 0.4
		"eletrico":
			grad.colors = PackedColorArray([Color(4.0, 4.0, 4.0), Color(1.2, 2.8, 4.0), Color(0.3, 0.6, 1.4, 0.0)])
			subir = 0.0
		"antivida":
			grad.colors = PackedColorArray([Color(1.6, 4.0, 1.4), Color(0.4, 1.8, 0.4), Color(0.05, 0.25, 0.05, 0.0)])
			subir = 1.5
		"arcano":
			grad.colors = PackedColorArray([Color(4.0, 2.4, 4.0), Color(2.2, 0.6, 3.6), Color(0.6, 0.1, 1.0, 0.0)])
			subir = 0.6
		"brasa":
			grad.colors = PackedColorArray([Color(4.0, 2.0, 0.6), Color(2.4, 0.6, 0.1), Color(0.2, 0.05, 0.0, 0.0)])
			subir = -2.0
		"chuva":
			grad.colors = PackedColorArray([Color(1.2, 1.8, 2.4, 0.8), Color(0.6, 1.0, 1.4, 0.6), Color(0.4, 0.6, 0.8, 0.0)])
			subir = -12.0
		_:
			grad.colors = PackedColorArray([Color(3.0, 1.6, 4.0), Color(1.2, 0.3, 2.4), Color(0.3, 0.0, 0.6, 0.0)])
			subir = 0.8
	grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	p.color_ramp = grad
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.4
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.spread = 180.0
	match modo:
		"aura":
			p.amount = 18
			p.lifetime = 0.9
			p.local_coords = false
			p.emission_sphere_radius = 0.38
			p.initial_velocity_min = 0.1
			p.initial_velocity_max = 0.4
			p.gravity = Vector3(0, subir * 0.5, 0)
		"queima":
			p.amount = 26
			p.lifetime = 0.8
			p.local_coords = false
			p.emission_sphere_radius = 0.45
			p.initial_velocity_min = 0.2
			p.initial_velocity_max = 0.6
			p.gravity = Vector3(0, subir * 0.8, 0)
		_:
			p.one_shot = true
			p.explosiveness = 0.95
			p.amount = int(36 * forca) + 8
			p.lifetime = 0.9
			p.emission_sphere_radius = 0.2
			p.direction = Vector3.UP
			p.initial_velocity_min = 2.0 * forca
			p.initial_velocity_max = 5.5 * forca
			p.damping_min = 2.0
			p.damping_max = 4.0
			p.gravity = Vector3(0, minf(subir, 0.0) * 1.5 - 3.0 if elemento != "fogo" else 1.5, 0)
			if elemento == "poeira":
				p.direction = Vector3.UP
				p.spread = 80.0
				p.initial_velocity_min = 0.8 * forca
				p.initial_velocity_max = 2.4 * forca
				p.gravity = Vector3(0, -1.5, 0)
			p.emitting = true
			p.finished.connect(p.queue_free)
	return p


## Nuvem de neve/poeira (pulo, deslize, golpe sem elemento).
func _poeira(ponto: Vector3, forca: float) -> void:
	var fx := _fx("poeira", "explosao", forca)
	fx.position = Vector3(ponto.x, 0.15, ponto.z)
	sala.add_child(fx)


## Explosão de golpe: cubinhos de cada elemento + clarão. Sem elementos, só poeira.
func _explosao(ponto: Vector3, elementos: Array, forca: float) -> void:
	if elementos.is_empty():
		return
	var cor := Color(0, 0, 0)
	for el: String in elementos:
		var da_bolsa := Bolsa.ELEMENTOS.has(el)
		var fx := _fx(el, "explosao", forca * (0.8 + 0.2 * bolsa.nivel(el) if da_bolsa else 1.0))
		fx.position = ponto
		sala.add_child(fx)
		cor += Bolsa.ELEMENTOS[el]["cor"] if da_bolsa else IAInimigos.COR_ELEM.get(el, Color(1, 1, 1))
	cor /= float(elementos.size())
	var luz := OmniLight3D.new()
	luz.light_color = cor
	luz.light_energy = 7.0 * forca
	luz.omni_range = 4.5
	luz.position = ponto + Vector3(0, 0.4, 0)
	sala.add_child(luz)
	var tw := luz.create_tween()
	tw.tween_property(luz, "light_energy", 0.0, 0.4)
	tw.tween_callback(luz.queue_free)
	if Graficos.atual() >= 1 and forca >= 0.35:
		_detalhe_explosao(ponto, cor, forca)


static var _tex_fumaca: GradientTexture2D


## Camada extra das explosões: faíscas esticadas pela velocidade, fumaça
## macia subindo e um anel de choque no chão.
func _detalhe_explosao(ponto: Vector3, cor: Color, forca: float) -> void:
	var raiz := Node3D.new()
	raiz.position = ponto
	sala.add_child(raiz)
	var faisca := CPUParticles3D.new()
	var risco := BoxMesh.new()
	risco.size = Vector3(0.018, 0.16, 0.018)
	var mf := StandardMaterial3D.new()
	mf.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mf.vertex_color_use_as_albedo = true
	mf.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mf.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	risco.material = mf
	faisca.mesh = risco
	faisca.amount = int(14 + 16 * forca)
	faisca.one_shot = true
	faisca.explosiveness = 1.0
	faisca.lifetime = 0.55
	faisca.particle_flag_align_y = true
	faisca.direction = Vector3.UP
	faisca.spread = 80.0
	faisca.initial_velocity_min = 3.0
	faisca.initial_velocity_max = 6.5 + 2.0 * forca
	faisca.gravity = Vector3(0, -11.0, 0)
	faisca.damping_min = 1.0
	faisca.damping_max = 3.0
	faisca.scale_amount_min = 0.6
	faisca.scale_amount_max = 1.4
	var rampa := Gradient.new()
	rampa.set_color(0, Color(1, 1, 0.92, 1))
	rampa.add_point(0.3, Color(cor.r * 1.6, cor.g * 1.6, cor.b * 1.6, 1))
	rampa.set_color(rampa.get_point_count() - 1, Color(cor.r, cor.g, cor.b, 0))
	faisca.color_ramp = rampa
	faisca.emitting = true
	raiz.add_child(faisca)
	if _tex_fumaca == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		_tex_fumaca = GradientTexture2D.new()
		_tex_fumaca.gradient = g
		_tex_fumaca.fill = GradientTexture2D.FILL_RADIAL
		_tex_fumaca.fill_from = Vector2(0.5, 0.5)
		_tex_fumaca.fill_to = Vector2(0.5, 0.0)
	var fumaca := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.7, 0.7)
	var mfu := StandardMaterial3D.new()
	mfu.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mfu.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mfu.vertex_color_use_as_albedo = true
	mfu.albedo_texture = _tex_fumaca
	quad.material = mfu
	fumaca.mesh = quad
	fumaca.amount = int(6 + 6 * forca)
	fumaca.one_shot = true
	fumaca.explosiveness = 0.85
	fumaca.lifetime = 1.3
	fumaca.direction = Vector3.UP
	fumaca.spread = 60.0
	fumaca.initial_velocity_min = 0.4
	fumaca.initial_velocity_max = 1.4
	fumaca.gravity = Vector3(0, 0.6, 0)
	fumaca.damping_min = 1.0
	fumaca.damping_max = 2.0
	fumaca.scale_amount_min = 0.6 * forca + 0.4
	fumaca.scale_amount_max = 1.4 * forca + 0.6
	var curva := Curve.new()
	curva.add_point(Vector2(0, 0.5))
	curva.add_point(Vector2(1, 1.8))
	fumaca.scale_amount_curve = curva
	var rf := Gradient.new()
	rf.set_color(0, Color(cor.r * 0.5 + 0.2, cor.g * 0.5 + 0.2, cor.b * 0.5 + 0.2, 0.0))
	rf.add_point(0.15, Color(0.32, 0.3, 0.3, 0.45))
	rf.set_color(rf.get_point_count() - 1, Color(0.18, 0.18, 0.2, 0.0))
	fumaca.color_ramp = rf
	fumaca.emitting = true
	raiz.add_child(fumaca)
	var anel := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.42
	tor.outer_radius = 0.5
	tor.rings = 32
	tor.ring_segments = 4
	var ma := StandardMaterial3D.new()
	ma.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ma.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ma.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ma.albedo_color = Color(cor.r, cor.g, cor.b, 0.8)
	tor.material = ma
	anel.mesh = tor
	anel.position = Vector3(0, 0.25 - ponto.y, 0)
	anel.scale = Vector3(0.4, 0.1, 0.4)
	raiz.add_child(anel)
	var ta := anel.create_tween()
	ta.tween_property(anel, "scale", Vector3(2.4 * forca + 0.6, 0.1, 2.4 * forca + 0.6), 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	ta.parallel().tween_property(ma, "albedo_color:a", 0.0, 0.35)
	var tr := raiz.create_tween()
	tr.tween_interval(1.6)
	tr.tween_callback(raiz.queue_free)


func _mostrar_titulo(titulo: String, descricao: String) -> void:
	_hud_titulo.text = titulo
	_hud_desc.text = descricao
	for l: Label in [_hud_titulo, _hud_desc]:
		l.modulate.a = 0.0
		var tw := l.create_tween()
		tw.tween_property(l, "modulate:a", 1.0, 0.6)
		tw.tween_interval(4.0)
		tw.tween_property(l, "modulate:a", 0.0, 1.5)


## A vida é desenhada pelo HudCombate; aqui só garante o limite.
func _atualizar_vida() -> void:
	vida = mini(vida, _vida_max())


func _criar_hud() -> void:
	var camada := CanvasLayer.new()
	add_child(camada)
	_hud = HudCombate.new(self)
	camada.add_child(_hud)
	_hud_andar = _rotulo(camada, Vector2(44, 28), 14, Color("#e9dfc8"))
	_hud_andar.add_theme_font_override("font", EstiloUI.fonte_espacada())
	_hud_moedas = _rotulo(camada, Vector2(40, 56), 20, Color("#ffd36b"))
	_atualizar_moedas()
	_hud_almas = _rotulo(camada, Vector2(40, 84), 20, Color("#c99bff"))
	_atualizar_almas()

	# bolsa: rótulo do golpe + espaços com o ícone de cada item
	var moldura := PanelContainer.new()
	var est_m := StyleBoxFlat.new()
	est_m.bg_color = Color(0, 0, 0, 0.5)
	est_m.border_color = Color("#f07a22")
	est_m.set_border_width_all(2)
	est_m.set_corner_radius_all(6)
	est_m.set_content_margin_all(3)
	moldura.add_theme_stylebox_override("panel", est_m)
	moldura.mouse_filter = Control.MOUSE_FILTER_IGNORE
	camada.add_child(moldura)
	_ancorar(moldura, Control.PRESET_BOTTOM_LEFT, 40, -306, 104, -242)
	_hud_arma_icone = TextureRect.new()
	_hud_arma_icone.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hud_arma_icone.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_hud_arma_icone.custom_minimum_size = Vector2(56, 56)
	moldura.add_child(_hud_arma_icone)
	_hud_golpe = _rotulo(camada, Vector2.ZERO, 17, Color("#e9dfc8"))
	_ancorar(_hud_golpe, Control.PRESET_BOTTOM_LEFT, 116, -290, 1000, -264)
	_hud_slots = HBoxContainer.new()
	_hud_slots.add_theme_constant_override("separation", 6)
	camada.add_child(_hud_slots)
	_ancorar(_hud_slots, Control.PRESET_BOTTOM_LEFT, 40, -208, 700, -164)
	for i in Bolsa.MAX_ESPACOS:
		var slot := PanelContainer.new()
		slot.custom_minimum_size = Vector2(44, 44)
		var est := StyleBoxFlat.new()
		est.bg_color = Color(0, 0, 0, 0.45)
		est.border_color = Color(1, 1, 1, 0.15)
		est.set_border_width_all(2)
		est.set_corner_radius_all(4)
		est.set_content_margin_all(2)
		slot.add_theme_stylebox_override("panel", est)
		var icone := TextureRect.new()
		icone.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icone.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		slot.add_child(icone)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hud_slots.add_child(slot)

	_hud_item = _rotulo(camada, Vector2.ZERO, 24, Color("#ffd36b"))
	_ancorar(_hud_item, Control.PRESET_CENTER_TOP, -500, 190, 500, 224)
	_hud_item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_hud_dica = _rotulo(camada, Vector2.ZERO, 19, Color("#9fe8ff"))
	_ancorar(_hud_dica, Control.PRESET_CENTER_TOP, -560, 236, 560, 300)
	_hud_dica.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_dica.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hud_dica.modulate.a = 0.0

	_cartao = PanelContainer.new()
	var est_c := StyleBoxFlat.new()
	est_c.bg_color = Color(0.025, 0.03, 0.045, 0.94)
	est_c.border_color = Color(1, 1, 1, 0.2)
	est_c.set_border_width_all(1)
	est_c.border_width_top = 4
	est_c.set_corner_radius_all(7)
	est_c.set_content_margin_all(16)
	est_c.shadow_color = Color(0, 0, 0, 0.5)
	est_c.shadow_size = 12
	_cartao.add_theme_stylebox_override("panel", est_c)
	_cartao.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cartao.z_index = 50
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 14)
	_cartao.add_child(linha)
	_cartao_icone = TextureRect.new()
	_cartao_icone.custom_minimum_size = Vector2(104, 104)
	_cartao_icone.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cartao_icone.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_cartao_icone.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	linha.add_child(_cartao_icone)
	_cartao_texto = RichTextLabel.new()
	_cartao_texto.bbcode_enabled = true
	_cartao_texto.fit_content = true
	_cartao_texto.scroll_active = false
	_cartao_texto.custom_minimum_size = Vector2(290, 0)
	_cartao_texto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cartao_texto.add_theme_font_size_override("normal_font_size", 17)
	_cartao_texto.add_theme_font_size_override("italics_font_size", 16)
	_cartao_texto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	linha.add_child(_cartao_texto)
	camada.add_child(_cartao)
	_posicionar_cartao(false)
	_cartao.visible = false

	_retrato_inv = RetratoInventario.new()
	camada.add_child(_retrato_inv)
	_ancorar(_retrato_inv, Control.PRESET_TOP_LEFT, 40, 128, 500, 760)
	_retrato_inv.visible = false
	_painel = PainelItens.new()
	camada.add_child(_painel)
	_ancorar(_painel, Control.PRESET_TOP_LEFT, 40, 128, 680, 138)
	_painel.visible = false
	_painel.destacado.connect(func(_sec: int, _i: int):
		var rot := "selecionado"
		if _loja_aberta:
			rot = "comprar" if _painel.sel_secao == 0 else "vender"
		_mostrar_cartao(_painel.item_selecionado(), rot))
	_painel.arrastado.connect(_arrastar_inv)
	_painel.arrastado_fora.connect(func(sec: int, i: int):
		if _inv_aberto and not _sentado and not _loja_aberta:
			_painel.selecionar(sec, i)
			_largar_selecionado())
	_painel.usar.connect(func(_sec: int, _i: int):
		if _loja_aberta:
			_negociar()
		elif _sentado:
			_fundir_selecionada()
		elif _inv_aberto:
			_usar_selecionado())
	_painel.escolhido.connect(func(_sec: int, _i: int):
		if _loja_aberta:
			_negociar()
		elif _sentado:
			_fundir_selecionada()
		else:
			Som.ui("mover")
			_mostrar_cartao(_painel.item_selecionado()))

	_hud_titulo = _rotulo(camada, Vector2.ZERO, 54, Color("#f3e9d2"))
	_hud_titulo.add_theme_font_override("font", EstiloUI.fonte("titulo"))
	_hud_titulo.add_theme_constant_override("outline_size", 10)
	_hud_titulo.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	_hud_titulo.add_theme_constant_override("shadow_offset_y", 3)
	_ancorar(_hud_titulo, Control.PRESET_TOP_WIDE, 0, 66, 0, 128)
	_hud_desc = _rotulo(camada, Vector2.ZERO, 23, Color("#c3c8d4"))
	_hud_desc.add_theme_font_override("font", EstiloUI.fonte("italico"))
	_ancorar(_hud_desc, Control.PRESET_TOP_WIDE, 0, 130, 0, 162)
	_hud_aviso = _rotulo(camada, Vector2.ZERO, 22, Color("#ffd9a0"))
	_ancorar(_hud_aviso, Control.PRESET_BOTTOM_WIDE, 0, -128, 0, -96)
	for l: Label in [_hud_titulo, _hud_desc, _hud_aviso]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var ajuda := _rotulo(camada, Vector2.ZERO, 14, Color("#8a93a3"))
	_hud_ajuda = ajuda
	_ancorar(ajuda, Control.PRESET_BOTTOM_LEFT, 40, -32, 1500, -12)
	ajuda.text = "WASD andar · Mouse mira · Clique golpe (segurar = forte · arco: puxar) · Direito guarda/aparar · Shift rolar · Q arma/bolsa · C agachar · R frasco · 1-6 atalhos · rodinha zoom · F arremessar bolsa · G escudo · L farol · E interagir · Tab bolsa · K árvore · M mapa · F1 ajuda · Esc pausa"

	_hud_narrador = _rotulo(camada, Vector2.ZERO, 14, Color("#8f7fd8"))
	_ancorar(_hud_narrador, Control.PRESET_BOTTOM_RIGHT, -420, -32, -24, -12)
	_hud_narrador.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	_minimapa = Minimapa.new()
	camada.add_child(_minimapa)
	_ancorar(_minimapa, Control.PRESET_TOP_RIGHT, -252, 24, -24, 224)

	_hud_morte = _rotulo(camada, Vector2.ZERO, 96, Color("#b3261e"))
	_ancorar(_hud_morte, Control.PRESET_CENTER, -700, -120, 700, 0)
	_hud_morte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_morte.text = "VOCÊ MORREU"
	_hud_epitafio = _rotulo(camada, Vector2.ZERO, 22, Color("#e9dfc8"))
	_ancorar(_hud_epitafio, Control.PRESET_CENTER, -560, 70, 560, 170)
	_hud_epitafio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_epitafio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hud_epitafio.visible = false
	_hud_morte.add_theme_constant_override("outline_size", 14)
	_hud_morte.visible = false

	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	camada.add_child(_fade)


func _ancorar(c: Control, preset: int, esq: float, topo: float, dir: float, baixo: float) -> void:
	c.set_anchors_preset(preset)
	c.offset_left = esq
	c.offset_top = topo
	c.offset_right = dir
	c.offset_bottom = baixo


func _rotulo(pai: Node, pos: Vector2, tamanho: int, cor: Color) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_size_override("font_size", tamanho)
	l.add_theme_color_override("font_color", cor)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 6)
	pai.add_child(l)
	return l


func _criar_ambiente() -> void:
	var env := Environment.new()
	_env = env
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#05070a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#5a6f8f")
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.15
	env.ssao_enabled = true
	env.ssao_radius = 0.6
	env.ssao_intensity = 1.6
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 0.9
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.025
	env.volumetric_fog_albedo = Color("#8899b0")
	env.volumetric_fog_anisotropy = 0.45
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var lua := DirectionalLight3D.new()
	_lua = lua
	lua.rotation_degrees = Vector3(-60, 30, 0)
	lua.light_color = Color("#7f9fd8")
	lua.light_energy = 0.15
	lua.shadow_enabled = true
	lua.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	lua.directional_shadow_max_distance = 32.0
	add_child(lua)
	var neve := CPUParticles3D.new()
	neve.amount = 250
	neve.lifetime = 10.0
	neve.preprocess = 10.0
	neve.position = Vector3(0, 6, 0)
	neve.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	neve.emission_box_extents = Vector3(8, 0.5, 7)
	neve.direction = Vector3.DOWN
	neve.initial_velocity_min = 0.1
	neve.initial_velocity_max = 0.3
	neve.gravity = Vector3(0.05, -0.35, 0)
	var floco := BoxMesh.new()
	floco.size = Vector3.ONE * 0.025
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#dbe8ff")
	mat.emission_enabled = true
	mat.emission = Color("#dbe8ff")
	mat.emission_energy_multiplier = 0.6
	floco.material = mat
	neve.mesh = floco
	add_child(neve)
	_neve = neve
	_nevasca_fx = neve.duplicate() as CPUParticles3D
	_nevasca_fx.amount = 900
	_nevasca_fx.lifetime = 3.0
	_nevasca_fx.preprocess = 0.0
	_nevasca_fx.gravity = Vector3(4.0, -1.5, 1.0)
	_nevasca_fx.initial_velocity_min = 2.0
	_nevasca_fx.initial_velocity_max = 4.0
	_nevasca_fx.emission_box_extents = Vector3(12, 1, 10)
	_nevasca_fx.emitting = false
	add_child(_nevasca_fx)
	eventos = EventosAndar.new()
	eventos.m = self
	add_child(eventos)


# --- Entrada ------------------------------------------------------------------

## Pausa, mapa ou árvore abertos (no co-op o mundo não para).
func _ui_cheia() -> bool:
	return _pausa.visible or _mapa.visible or _arvore_ui.visible


func _unhandled_input(evento: InputEvent) -> void:
	if "--write-movie" in OS.get_cmdline_args():
		return
	if coop and _ui_cheia():
		return
	if ideias.modal_aberto():
		if evento is InputEventKey and evento.pressed and not evento.echo:
			ideias.tecla_modal((evento as InputEventKey).keycode)
		return
	if ideias.caido:
		if evento is InputEventKey and evento.pressed and (evento as InputEventKey).keycode == KEY_R:
			ideias.desistir()
		return
	if evento is InputEventMouseButton:
		var mb := evento as InputEventMouseButton
		if _inv_aberto or _morto or _loja_aberta:
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and _clique_interagir():
				_clique_t = -1.0
			elif mb.pressed:
				_clique_t = 0.0
			else:
				_soltar_clique()
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed:
				_guarda_apertar()
			else:
				_guarda_soltar()
		elif mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			# rodinha: zoom (pra cima aproxima)
			var passo := -0.08 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 0.08
			_zoom_alvo = clampf(_zoom_alvo + passo * maxf(1.0, mb.factor), 0.5, 1.45)
		return
	if not (evento is InputEventKey and evento.pressed and not evento.echo):
		return
	var tecla := (evento as InputEventKey).keycode
	if _loja_aberta:
		match tecla:
			KEY_W, KEY_UP: _painel.mover(0, -1)
			KEY_S, KEY_DOWN: _painel.mover(0, 1)
			KEY_A, KEY_LEFT: _painel.mover(-1, 0)
			KEY_D, KEY_RIGHT: _painel.mover(1, 0)
			KEY_E, KEY_ENTER, KEY_KP_ENTER: _negociar()
			KEY_ESCAPE, KEY_TAB: _fechar_loja()
		return
	if _inv_aberto:
		match tecla:
			KEY_W, KEY_UP: _painel.mover(0, -1)
			KEY_S, KEY_DOWN: _painel.mover(0, 1)
			KEY_A, KEY_LEFT: _painel.mover(-1, 0)
			KEY_D, KEY_RIGHT: _painel.mover(1, 0)
			KEY_X: _largar_selecionado()
			KEY_Q: _bolso_selecionado()
			KEY_E, KEY_ENTER, KEY_KP_ENTER: _fundir_selecionada() if _sentado else _usar_selecionado()
			KEY_T: _transferir_selecionado()
			KEY_O: _organizar()
			KEY_1, KEY_KP_1: _atalho_selecionado(0)
			KEY_2, KEY_KP_2: _atalho_selecionado(1)
			KEY_3, KEY_KP_3: _atalho_selecionado(2)
			KEY_4, KEY_KP_4: _atalho_selecionado(3)
			KEY_5, KEY_KP_5: _atalho_selecionado(4)
			KEY_6, KEY_KP_6: _atalho_selecionado(5)
			KEY_R:
				if _sentado and _fogueira_atual == sala.fogueira_pos:
					_levantar()
					_descansar()
			KEY_TAB, KEY_ESCAPE, KEY_I: _levantar() if _sentado else _alternar_inventario()
		return
	match tecla:
		KEY_ESCAPE:
			_pausa.abrir()
		KEY_TAB, KEY_I:
			_alternar_inventario()
		KEY_SPACE:
			_pular()
		KEY_SHIFT:
			_esquivar()
		KEY_C, KEY_CTRL:
			_alternar_agachar()
		KEY_R:
			_beber()
		KEY_Q:
			_trocar_arma()
		KEY_K, KEY_P:
			_arvore_ui.abrir()
		KEY_F1:
			_ajuda_t = 25.0
		KEY_M:
			_mapa.abrir()
		KEY_F:
			_arremessar()
		KEY_G:
			ideias.arremessar_escudo()
		KEY_L:
			ideias.alternar_farol()
		KEY_T:
			if coop:
				coop.alternar_tocha()
		KEY_1, KEY_KP_1: _usar_atalho(0)
		KEY_2, KEY_KP_2: _usar_atalho(1)
		KEY_3, KEY_KP_3: _usar_atalho(2)
		KEY_4, KEY_KP_4: _usar_atalho(3)
		KEY_5, KEY_KP_5: _usar_atalho(4)
		KEY_6, KEY_KP_6: _usar_atalho(5)
		KEY_E:
			if _interacao.is_valid() and not _transicao and not _morto:
				_interacao.call()
		KEY_N:
			_nova_seed()
		KEY_F2:
			get_tree().change_scene_to_file("res://scenes/vitrine/bestiario.tscn")
		KEY_F3:
			get_tree().change_scene_to_file("res://scenes/vitrine/vitrine.tscn")


## Teste de fumaça das ideias: chama cada sistema e imprime o que aconteceu.
## Teste: invoca cada criatura e força cada golpe novo (--acao=ataques [--ataque=nome]).
func _testar_ataques() -> void:
	var filtro := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--ataque="):
			filtro = arg.trim_prefix("--ataque=")
	for e in sala.inimigos.duplicate():
		ia._limpar_inimigo(e)
		(e["rig"] as Node).queue_free()
		sala.inimigos.erase(e)
	var n := 0
	for nome: String in AtaquesExtras.EXTRAS:
		for at: Dictionary in AtaquesExtras.EXTRAS[nome]:
			if filtro != "" and at["nome"] != filtro:
				continue
			vida = _vida_max()
			_invulneravel = 9999.0 if filtro == "" else 0.0
			var e := invocar(nome, jogador.position + Vector3(0.5, 0, 3.6))
			await get_tree().create_timer(0.5, false).timeout
			if not sala.inimigos.has(e):
				continue
			ia._cancelar(e)
			e["recarga"] = 99.0
			var at_real: Dictionary = at
			for a: Dictionary in e["perfil"]["ataques"]:
				if a["nome"] == at["nome"]:
					at_real = a
			ia._comecar(e, at_real)
			print("ATAQUE %d %s / %s" % [n, nome, at["nome"]])
			n += 1
			await get_tree().create_timer(3.4 if filtro == "" else 30.0, false).timeout
			if sala.inimigos.has(e):
				ia._limpar_inimigo(e)
				(e["rig"] as Node).queue_free()
				sala.inimigos.erase(e)
	print("ATAQUES TESTADOS: %d de %d" % [n, AtaquesExtras.total()])


func _testar_ideias() -> void:
	var rng_t := RandomNumberGenerator.new()
	rng_t.seed = 4
	var passo := func(nome: String): print("[teste] ", nome)
	almas = 200
	_atualizar_almas()
	bolsa.equipado["escudo"] = Itens.gerar(rng_t, 2, 1, "broquel")
	bolsa.equipado["bolso"] = Itens.gerar(rng_t, 2, 1, "espada")
	bolsa.adicionar(Itens.gerar(rng_t, 2, 1, "brasa_viva"))
	arma_ativa = true
	_atualizar_bolsa()
	passo.call("escudo")
	ideias.arremessar_escudo()
	await get_tree().create_timer(1.2).timeout
	passo.call("ricochete")
	_arremessar()
	await get_tree().create_timer(1.5).timeout
	_recolher_bolsa()
	passo.call("sinal")
	_efeito_lancado("sinal_grudento", jogador.position + Vector3(2, 0, 0))
	passo.call("ferreiro")
	ideias._reforjar("bolso", 2, 10)
	ideias._reforjar("escudo", 1, 10)
	print("[teste] arma: ", bolsa.equipado["bolso"]["nome"])
	passo.call("pacto")
	ideias._aceitar_pacto(Ideias.PACTOS[0])
	print("[teste] vida max ", _vida_max(), " mult ", ideias.mult_dano())
	passo.call("memoria")
	for k in 50:
		ideias._memoria_arma({"nome": "goblin_catador"})
	print("[teste] arma: ", bolsa.equipado["bolso"]["nome"])
	passo.call("fraqueza")
	print("[teste] goblin teme ", Ideias.fraqueza("goblin_catador"))
	for ev in ["eclipse", "magnetica", "cinzas", "lua_sangue"]:
		passo.call("evento " + ev)
		eventos.forcar(ev)
		await get_tree().create_timer(1.0).timeout
	eventos.forcar("")
	passo.call("farol")
	ideias.alternar_farol()
	ideias.alternar_farol()
	ideias.combustivel = 10.0
	_aplicar_buff(Itens.consumivel("cristal_luz"))
	print("[teste] combustivel ", ideias.combustivel)
	passo.call("modal")
	ideias._abrir_ferreiro()
	await get_tree().create_timer(0.5).timeout
	ideias.tecla_modal(KEY_ESCAPE)
	ideias._abrir_pacto()
	ideias.fechar_modal()
	passo.call("provocar")
	print("[teste] ", ideias.provocar_morte("Goblin Teste"), " | ", ideias.provocar_morte("Goblin Teste"))
	for k in 4:
		ideias.ao_atravessar("o")
	passo.call("parede")
	if not sala.inimigos.is_empty():
		ideias.contra_parede(sala.inimigos[0], Vector3(3, 0, 0))
	passo.call("fim")


## Nova expedição: seed nova, andar 1, bolsa vazia.
func _nova_seed() -> void:
	if _transicao or _morto or coop:
		return
	_seed = randi() % 1000000
	_numero = 1
	bolsa.esvaziar()
	moedas = 0
	almas = 0
	explorador_n += 1
	arma_ativa = true
	_nova_arvore()
	_atualizar_moedas()
	_atualizar_bolsa()
	vida = _vida_max()
	frascos = frascos_max()
	postura = 0.0
	_atualizar_vida()
	_novo_andar()


func _ler_argumentos() -> void:
	for arg in OS.get_cmdline_user_args():
		var partes := arg.trim_prefix("--").split("=", true, 1)
		if partes.size() < 2:
			continue
		match partes[0]:
			"captura": _captura = partes[1]
			"tempo": _tempo_captura = partes[1].to_float()
			"seed": _seed = partes[1].to_int()
			"sala": _sala_inicial = partes[1].to_int()
			"escuro": _forcar_escuro = partes[1] == "1"
			"evento": EventosAndar.forcado = partes[1]
			"auto": _auto = partes[1] == "1"
			"kit": _kit = partes[1].to_int()
			"retrato": _retrato = partes[1]
			"acao": _acao_teste = partes[1]
			"andar": _numero = maxi(1, partes[1].to_int())
			"perf": _perf = partes[1] == "1"
			"bioma": Biomas.forcado = partes[1]
			"arma":
				Itens.base_inicial = partes[1]
				bolsa.equipado["bolso"] = Itens.arma_inicial()
