#funciones.R -----------------------------------------------------------------
#funciones propias del proyecto. Se usan en index.qmd y en
# scripts/04_validacion_diccionario.qmd (un solo lugar para no duplicar
# código). Las dos funciones aplican las mismas reglas del diccionario de
# datos (README):
# - sitio_id + profundidad_cm: cada combinación aparece una sola vez
#   (un ID repetido duplicaría filas al unir tablas con left_join)
# - tipo_cobertura: solo parque_cesped, borde_carretera o bosque_urbano, sin NA
#   (es parte del diseño del muestreo, todos los sitios deben tenerla)
# - cos_pct: entre 0 y 15%, NA permitido (~3% de muestras perdidas, MCAR)
# - cone_index_mpa: entre 0 y 5 MPa, NA permitido (límite del penetrómetro,
#   MNAR)

#validar_suelos(): revisión por COLUMNA ----------------------------------------
#entrada: una tabla con una fila por sitio x profundidad y esas columnas.
#salida: imprime OK o FALLA para cada revisión y devuelve (de forma invisible)
#TRUE si todo está bien y FALSE si algo falla.

validar_suelos <- function(datos) {
  #estructural: duplicated() marca las filas cuyo sitio_id + profundidad ya
  # apareció antes
  id_ok <- !any(duplicated(datos[, c("sitio_id", "profundidad_cm")]))

  #estructural: %in% da FALSE para un NA o una categoría que no está en el
  # diseño
  cobertura_ok <- all(datos$tipo_cobertura %in%
                        c("parque_cesped", "borde_carretera", "bosque_urbano"))

  #contenido: COS entre 0 y 15% (na.rm = TRUE ignora los NA, que están
  # permitidos)
  cos_ok <- all(datos$cos_pct >= 0 & datos$cos_pct <= 15, na.rm = TRUE)

  #contenido: resistencia a la penetración entre 0 y 5 MPa (NA permitido)
  cone_ok <- all(datos$cone_index_mpa >= 0 & datos$cone_index_mpa <= 5,
                 na.rm = TRUE)

  #ifelse(): si la revisión dio TRUE escribe "OK"; si dio FALSE (o NA),
  # "FALLA". isTRUE() evita un error cuando la columna no existe y la
  # revisión queda vacía.
  marca <- function(x) ifelse(isTRUE(x), "OK", "FALLA")

  cat("ID único por sitio y profundidad:", marca(id_ok),        "\n")
  cat("Cobertura válida:                ", marca(cobertura_ok), "\n")
  cat("COS 0-15%:                       ", marca(cos_ok),       "\n")
  cat("Penetrómetro 0-5 MPa:            ", marca(cone_ok),      "\n")

  invisible(isTRUE(id_ok) & isTRUE(cobertura_ok) &
              isTRUE(cos_ok) & isTRUE(cone_ok))
}

#marcar_filas(): revisión por FILA ---------------------------------------------
#validar_suelos() dice QUÉ columna tiene problemas; marcar_filas() dice en QUÉ
# fila están y POR QUÉ, para poder revisarlas (incluso a mano) y corregirlas.
#entrada: la misma tabla de validar_suelos().
#salida: la tabla con dos columnas nuevas:
# - flag: TRUE = la fila NO cumple alguna regla (hay que revisarla);
#   FALSE = la fila está bien. Ojo: TRUE marca el problema, no lo bueno.
# - motivo: las reglas que no cumple, separadas por "; " ("ok" si ninguna).
#sum(tabla$flag) cuenta cuántas filas hay que revisar (cada TRUE vale 1).

marcar_filas <- function(datos) {
  #cada regla da TRUE cuando la fila NO cumple; por eso se usa ! (negación)
  #fromLast = TRUE marca también la primera aparición del ID repetido
  claves    <- datos[, c("sitio_id", "profundidad_cm")]
  id_malo   <- duplicated(claves) | duplicated(claves, fromLast = TRUE)
  cobertura_mala <- !(datos$tipo_cobertura %in%
                        c("parque_cesped", "borde_carretera", "bosque_urbano"))
  #los NA están permitidos: solo se marca un valor que existe y sale del rango
  cos_malo  <- !is.na(datos$cos_pct) &
    !(datos$cos_pct >= 0 & datos$cos_pct <= 15)
  cone_malo <- !is.na(datos$cone_index_mpa) &
    !(datos$cone_index_mpa >= 0 & datos$cone_index_mpa <= 5)

  #ifelse(): si la regla falla escribe el motivo; si no, deja NA
  motivos <- cbind(ifelse(id_malo, "ID repetido", NA),
                   ifelse(cobertura_mala, "cobertura no válida", NA),
                   ifelse(cos_malo, "COS fuera de 0-15%", NA),
                   ifelse(cone_malo, "penetrómetro fuera de 0-5 MPa", NA))

  datos$flag <- id_malo | cobertura_mala | cos_malo | cone_malo
  #apply() recorre cada fila y une los motivos que no son NA
  datos$motivo <- apply(motivos, 1, function(m) {
    m <- m[!is.na(m)]
    #ifelse(): sin motivos la fila queda "ok"
    ifelse(length(m) == 0, "ok", paste(m, collapse = "; "))
  })
  datos
}
