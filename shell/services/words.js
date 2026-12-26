.pragma library

// Wallhaven's tags are in English. These are the words one looks for in a
// wallpaper, so that searching in Spanish finds the same pictures.
// "spanish=english", without accents; phrases first.
const phrases = {
    "puesta de sol": "sunset", "puestas de sol": "sunset", "salida del sol": "sunrise", "noche estrellada": "starry night", "cielo estrellado": "starry sky",
    "aurora boreal": "aurora", "via lactea": "milky way", "agujero negro": "black hole", "ciencia ficcion": "science fiction", "blanco y negro": "monochrome",
    "arte digital": "digital art", "flor de cerezo": "cherry blossom", "flores de cerezo": "cherry blossom", "nave espacial": "spaceship", "nueva york": "new york",
    "rio de janeiro": "rio de janeiro", "coche deportivo": "sports car", "coches deportivos": "sports car", "luces de neon": "neon lights", "video juego": "video games"
}
const book = {}
for (const p of ("bosque=forest selva=jungle montana=mountain cordillera=mountains colina=hill valle=valley pradera=meadow campo=field desierto=desert duna=dunes cueva=cave volcan=volcano lava=lava acantilado=cliff "
    + "mar=sea oceano=ocean ola=waves playa=beach costa=coast isla=island rio=river lago=lake cascada=waterfall catarata=waterfall agua=water submarino=underwater hielo=ice glaciar=glacier nieve=snow nevado=snow "
    + "lluvia=rain tormenta=storm rayo=lightning relampago=lightning nube=clouds niebla=mist viento=wind cielo=sky sol=sun luna=moon estrella=stars planeta=planet galaxia=galaxy espacio=space universo=universe "
    + "nebulosa=nebula cometa=comet eclipse=eclipse cohete=rocket satelite=satellite astronauta=astronaut nave=spaceship tierra=earth mundo=world marte=mars saturno=saturn jupiter=jupiter "
    + "noche=night nocturno=night dia=day amanecer=sunrise atardecer=sunset anochecer=dusk ocaso=sunset primavera=spring verano=summer otono=fall invierno=winter navidad=christmas "
    + "naturaleza=nature paisaje=landscape arbol=trees hoja=leaves flor=flowers rosal=rose girasol=sunflowers tulipan=tulips lavanda=lavender cerezo=cherry seta=mushroom hongo=mushroom planta=plants hierba=grass jardin=garden parque=park "
    + "ciudad=city pueblo=village calle=street callejon=alley edificio=building rascacielos=skyscraper puente=bridge carretera=road camino=path autopista=highway tren=train estacion=station puerto=harbor aeropuerto=airport "
    + "casa=house cabana=cabin castillo=castle palacio=palace templo=temple iglesia=church catedral=cathedral faro=lighthouse torre=tower ruina=ruins arquitectura=architecture ventana=window puerta=door escalera=stairs habitacion=room escritorio=desk "
    + "coche=car carro=car auto=car automovil=car deportivo=sports moto=motorcycle motocicleta=motorcycle camion=truck bicicleta=bicycle barco=ship velero=sailboat avion=aircraft helicoptero=helicopter tanque=tank "
    + "ordenador=computer computadora=computer teclado=keyboard codigo=code programacion=programming tecnologia=technology pantalla=screen circuito=circuit telefono=phone reloj=clock "
    + "animal=animals perro=dog cachorro=puppy gato=cat lobo=wolf zorro=fox leon=lion tigre=tiger pantera=panther oso=bear caballo=horse ciervo=deer conejo=rabbit pajaro=birds ave=birds aguila=eagle buho=owl cuervo=raven "
    + "pez=fish peces=fish ballena=whale delfin=dolphin tiburon=shark pulpo=octopus medusa=jellyfish tortuga=turtle serpiente=snake rana=frog mariposa=butterfly arana=spider abeja=bee insecto=insect dinosaurio=dinosaur "
    + "mujer=women chica=girl hombre=men chico=boy nino=children persona=people cara=face ojo=eyes pelo=hair mano=hands mascara=mask calavera=skull esqueleto=skeleton silueta=silhouette retrato=portrait "
    + "espada=sword guerrero=warrior caballero=knight mago=wizard bruja=witch demonio=demon monstruo=monster fantasma=ghost vampiro=vampire dios=god soldado=soldier guerra=war arma=weapon batalla=battle magia=magic fantasia=fantasy "
    + "futurista=futuristic futuro=future abandonado=abandoned antiguo=ancient viejo=old juego=game videojuego=video+games pelicula=movie musica=music guitarra=guitar futbol=soccer baloncesto=basketball deporte=sport "
    + "abstracto=abstract minimalista=minimalism minimalismo=minimalism geometrico=geometry geometria=geometry patron=pattern textura=texture degradado=gradient simetria=symmetry linea=lines circulo=circle cuadrado=square triangulo=triangle fondo=background "
    + "colorido=colorful color=colorful oscuro=dark brillante=bright negro=black blanco=white rojo=red azul=blue verde=green amarillo=yellow naranja=orange morado=purple purpura=purple violeta=violet rosa=pink gris=gray marron=brown dorado=gold oro=gold plateado=silver plata=silver turquesa=turquoise celeste=cyan "
    + "luz=light luces=lights sombra=shadow reflejo=reflection fuego=fire llama=flames humo=smoke ceniza=ash cristal=glass vidrio=glass madera=wood piedra=stone roca=rocks arena=sand papel=paper libro=books cafe=coffee comida=food fruta=fruit "
    + "mapa=map bandera=flag globo=balloon corazon=heart amor=love muerte=death soledad=alone solo=alone triste=sad feliz=happy tranquilo=peaceful relajante=calm bonito=beautiful hermoso=beautiful lindo=cute tierno=cute "
    + "fotografia=photography foto=photography dibujo=drawing pintura=painting arte=art acuarela=watercolor ilustracion=illustration japon=japan japones=japanese china=china chino=chinese espana=spain francia=france italia=italy londres=london noruega=norway suiza=switzerland islandia=iceland egipto=egypt").split(" ")) {
    const [es, en] = p.split("=")
    book[es] = en.replace("+", " ")
}
const small = ["de", "del", "la", "el", "los", "las", "en", "y", "con", "un", "una", "unos", "unas", "al", "a", "por", "sobre", "para"]

function plain(s) { return s.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "") }

function word(w) {
    const p = plain(w)
    for (const form of [p, p.replace(/s$/, ""), p.replace(/es$/, ""), p.replace(/as?$/, "o")]) if (Object.prototype.hasOwnProperty.call(book, form)) return book[form]
    return ""
}

// The same search in English, or the text as it was when there is nothing to change.
function english(text) {
    let left = " " + plain(text).replace(/\s+/g, " ").trim() + " ", hit = false
    const kept = []
    for (const p in phrases) if (left.includes(" " + p + " ")) { left = left.replace(" " + p + " ", " "); kept.push(phrases[p]); hit = true }
    const rest = left.trim().split(" ").filter(w => w).map(w => { const e = word(w); if (e) hit = true; return e || (small.includes(w) ? "" : w) }).filter(w => w)
    return hit ? [...kept, ...rest].join(" ") : text
}

// What to ask, in order: Wallhaven wants every word at once; when that finds
// nothing, any of them will do.
function ways(text, literal) {
    const t = text.trim().replace(/\s+/g, " ")
    if (/(^|\s)[+\-@"(|]|(^|\s)(id|like|type):/.test(t)) return [t]        // already in Wallhaven's own terms
    const en = literal ? t : english(t), some = en.split(" ").filter(w => !small.includes(w))
    return [...(en === t ? [t] : [en, t]), ...(some.length > 1 ? [some.join(" | ")] : [])]
}
