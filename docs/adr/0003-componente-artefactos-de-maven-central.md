# 0003 · La suite de componente compila solo `services`; el resto sale de Maven Central

**Estado:** aceptada (2026-12-22). **Decide:** Juan, al aprobar el plan de KC-10. **Relacionado:** ADR-0002 (versión 26.8.4).

## Contexto

La suite de componente (D1) prueba clases del módulo `services` de Keycloak. En la entrega se compilaba `services` con sus 15
módulos dependientes, y la primera vez tomó 12 min 42 s con 32 CPU. El criterio original de KC-10 pedía bajar el árbol completo de
26.8.4 y hacer lo mismo. A diferencia de `d22c7c58`, que era un commit de `main`, 26.8.4 es un release: sus módulos ya
compilados están publicados en Maven Central.

## Decisión

Se descargan las fuentes del tag 26.8.4 (`KEYCLOAK_COMMIT` en `versions.env`), solo `services`, `js` y los archivos de la raíz. Se
compila **solo `services`**, que es donde están las clases bajo prueba. Los demás módulos de Keycloak son los artefactos oficiales
`26.8.4` de Maven Central.

`verify-component.sh` lo comprueba en cada corrida y termina en error si no se cumple:

- la versión de las fuentes es la de `KEYCLOAK_IMAGE`;
- Maven corre con `-C`: falla si el checksum de una descarga no coincide;
- todo artefacto de `org.keycloak` es exactamente de esa versión y viene de `central`, sin SNAPSHOT ni rangos de versión.

## Lo que se deja de comprobar

- Que los otros 15 módulos compilen desde las fuentes del tag, y que su código sea el de los artefactos publicados. Se confía en el
  proceso de publicación de Keycloak. El checksum prueba que la descarga llegó íntegra, no quién la compiló.
- Las fallas inyectadas en otros módulos: `FX-13` cambia `server-spi` y ya no se puede correr.
- Un artefacto que ya está en la caché no se vuelve a verificar; se verificó al descargarlo.

Este nivel tampoco prueba la imagen publicada: prueba el código fuente del mismo release. La imagen la prueban KC-08 y KC-09.

## Alternativas

- **Árbol completo con `-am`:** comprueba también los otros módulos. En la entrega, compilarlo tomó 12 min 42 s; compilar solo
  `services` y probar tomó 5 min 1 s la primera vez en la misma máquina. No agrega casos: las pruebas solo ejercitan clases de
  `services`. No se midió en GitHub.
- **Quedarse en `d22c7c58`:** no hizo falta; los 114 casos de la entrega pasan en 26.8.4 sin cambios.
