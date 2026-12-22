# KC-08 · Suite de sistema contra la imagen publicada

Medido el 2026-12-22 en Windows 11 con Docker Desktop (32 CPU). Imagen: la de `prod.tfvars`,
`ghcr.io/jdcarranzas/keycloak-e2e@sha256:9d4749cd1b00fde63e25185e202f4706467d98884a0c6ee1d60414fad4206cd2` (Keycloak 26.8.4).

Un factor a la vez (R4): entre la columna 1 y la 2 cambia solo la versión; entre la 2 y la 3, solo la topología.

| | 1 · `d22c7c58`, compose de D3 | 2 · 26.8.4, compose de D3 | 3 · 26.8.4, `platform/` (2 réplicas + HAProxy) |
|---|---|---|---|
| PASS | 56 | 54 | 54 |
| FAIL | 1 (T24) | 3 (T10, T11, T24) | 3 (T10, T11, T24) |
| Duración, con despliegue y limpieza | 84 s | 73 s | 106, 108 y 106 s |

Comando: `just verify-system` (columna 3), `just verify-system compose` (2) y lo mismo con `KC_IMAGE` = imagen histórica (1).
La columna 3 son tres corridas seguidas con el mismo veredicto en los 57 casos.

## Qué cambió y por qué

- **T10 y T11 (versión).** Un alias con `*` o con `/` se rechaza con 400 en 26.8.4 (`ReservedCharValidator`); `d22c7c58` lo acepta porque
  reemplazó esa validación por `OrganizationsValidation`. Aceptados como fallos esperados estrictos (`D3-V1`).
- **T24 (sin cambio).** Un dominio de 11 partes se sigue aceptando (`D3-H1`).
- **Topología:** ningún veredicto cambió.
- **U4 (prueba).** En la tercera corrida de una serie anterior, U4 falló por la espera de `pages.py`, no por Keycloak: la página ya
  mostraba "Account is disabled", lo esperado. Chrome avisó que el nodo ya no estaba en el documento con un error que Selenium no trata
  como `stale`. Se corrigió la espera, sin tocar la aserción, y se repitió la serie completa. Las tres corridas de arriba son las
  posteriores a la corrección; la columna 1 es anterior a ella.

## Aislamiento

Los planes solo crean `keycloak-verify-prod-*` (10 recursos). Al terminar cada corrida no quedó nada con ese prefijo y la lista de los
demás contenedores (id, nombre y estado) fue igual a la de antes. Las corridas completas no se versionan.

## Caso por caso

| Caso | Requisito | Prueba | 1 | 2 | 3 | Causa |
|---|---|---|---|---|---|---|
| T01 | FR-01,FR-03 | `test_t01_name_only_creates_an_enabled_org_with_alias_from_name` | PASS | PASS | PASS |  |
| T02 | FR-01 | `test_t02_every_optional_field_is_stored` | PASS | PASS | PASS |  |
| T03 | FR-02 | `test_blank_names_are_rejected[T03]` | PASS | PASS | PASS |  |
| T04 | FR-02 | `test_blank_names_are_rejected[T04]` | PASS | PASS | PASS |  |
| T05 | FR-02 | `test_t05_a_duplicated_name_is_rejected` | PASS | PASS | PASS |  |
| T06 | FR-03 | `test_alias_characters[T06]` | PASS | PASS | PASS |  |
| T07 | FR-03 | `test_alias_characters[T07]` | PASS | PASS | PASS |  |
| T08 | FR-03 | `test_alias_characters[T08]` | PASS | PASS | PASS |  |
| T09 | FR-03 | `test_alias_characters[T09]` | PASS | PASS | PASS |  |
| T10 | FR-03 | `test_alias_characters[T10]` | PASS | FAIL | FAIL | **Versión**: `D3-V1` |
| T11 | FR-03 | `test_alias_characters[T11]` | PASS | FAIL | FAIL | **Versión**: `D3-V1` |
| T12 | FR-03 | `test_alias_characters[T12]` | PASS | PASS | PASS |  |
| T13 | FR-03 | `test_t13_a_name_with_forbidden_characters_needs_an_alias` | PASS | PASS | PASS |  |
| T14 | FR-03 | `test_t14_a_duplicated_alias_is_rejected` | PASS | PASS | PASS |  |
| T15 | FR-03 | `test_t15_the_alias_cannot_be_changed` | PASS | PASS | PASS |  |
| T16 | FR-04 | `test_t16_a_domain_cannot_be_shared_by_two_orgs` | PASS | PASS | PASS |  |
| T17 | FR-04,FR-05 | `test_t17_the_same_domain_in_other_case_is_the_same_domain` | PASS | PASS | PASS |  |
| T18 | FR-05 | `test_t18_domains_are_stored_in_lowercase` | PASS | PASS | PASS |  |
| T19 | FR-06 | `test_domain_shape_rules[T19]` | PASS | PASS | PASS |  |
| T20 | FR-06 | `test_domain_shape_rules[T20]` | PASS | PASS | PASS |  |
| T21 | FR-06 | `test_domain_shape_rules[T21]` | PASS | PASS | PASS |  |
| T22 | FR-06 | `test_domain_shape_rules[T22]` | PASS | PASS | PASS |  |
| T23 | FR-06 | `test_domain_shape_rules[T23]` | PASS | PASS | PASS |  |
| T24 | FR-06 | `test_domain_shape_rules[T24]` | FAIL | FAIL | FAIL | Sin cambio: defecto conocido `D3-H1` |
| T24b | FR-06 | `test_domain_shape_rules[T24b]` | PASS | PASS | PASS |  |
| T24c | FR-06 | `test_domain_shape_rules[T24c]` | PASS | PASS | PASS |  |
| T25 | FR-07 | `test_t25_an_existing_user_becomes_an_unmanaged_member` | PASS | PASS | PASS |  |
| T26 | FR-07 | `test_t26_adding_the_same_member_twice_is_rejected` | PASS | PASS | PASS |  |
| T27 | FR-07 | `test_t27_a_user_that_does_not_exist_cannot_be_added` | PASS | PASS | PASS |  |
| T28 | FR-08 | `test_t28_removing_an_unmanaged_member_keeps_the_user` | PASS | PASS | PASS |  |
| T29 | FR-09 | `test_t29_unmanaged_to_managed` | PASS | PASS | PASS |  |
| T30 | FR-09 | `test_t30_managed_to_unmanaged` | PASS | PASS | PASS |  |
| T31 | FR-08,FR-09 | `test_t31_removing_a_managed_member_removes_the_user` | PASS | PASS | PASS |  |
| T32 | FR-09 | `test_t32_an_unknown_membership_type_is_rejected` | PASS | PASS | PASS |  |
| T33 | FR-10 | `test_t33_inviting_sends_one_email_with_a_link_and_leaves_a_pending_invitation` | PASS | PASS | PASS |  |
| T34 | FR-10 | `test_an_invalid_email_is_rejected_and_nothing_is_sent[T34]` | PASS | PASS | PASS |  |
| T34b | FR-10 | `test_an_invalid_email_is_rejected_and_nothing_is_sent[T34b]` | PASS | PASS | PASS |  |
| T35 | FR-11 | `test_t35_resending_sends_a_new_email_for_the_same_invitation` | PASS | PASS | PASS |  |
| T36 | FR-11 | `test_t36_a_deleted_invitation_is_no_longer_listed` | PASS | PASS | PASS |  |
| T37 | FR-10 | `test_t37_inviting_an_existing_user_emails_that_user` | PASS | PASS | PASS |  |
| T38 | FR-13 | `test_who_can_authenticate[T38]` | PASS | PASS | PASS |  |
| T39 | FR-13 | `test_who_can_authenticate[T39]` | PASS | PASS | PASS |  |
| T40 | FR-13 | `test_who_can_authenticate[T40]` | PASS | PASS | PASS |  |
| T41 | FR-13 | `test_who_can_authenticate[T41]` | PASS | PASS | PASS |  |
| T42 | FR-13 | `test_t42_a_disabled_org_can_still_be_managed` | PASS | PASS | PASS |  |
| T43 | FR-13 | `test_t43_enabling_again_restores_the_managed_member` | PASS | PASS | PASS |  |
| T44 | FR-13,FR-10 | `test_t44_a_disabled_org_cannot_invite` | PASS | PASS | PASS |  |
| T45 | FR-14 | `test_t45_a_deleted_org_is_gone` | PASS | PASS | PASS |  |
| T46 | FR-14 | `test_what_happens_to_members[T46]` | PASS | PASS | PASS |  |
| T47 | FR-14 | `test_what_happens_to_members[T47]` | PASS | PASS | PASS |  |
| T48 | FR-14 | `test_t48_deleting_an_org_that_does_not_exist` | PASS | PASS | PASS |  |
| U1 | FR-01,FR-05 | `test_u1_an_admin_creates_an_organization` | PASS | PASS | PASS |  |
| U2 | FR-02 | `test_u2_a_duplicated_name_shows_an_error` | PASS | PASS | PASS |  |
| U3 | FR-10,FR-12,FR-07 | `test_u3_an_invited_person_registers_and_becomes_a_member` | PASS | PASS | PASS |  |
| U4 | FR-07,FR-13,FR-14 | `test_u4_disabling_and_deleting_an_org_locks_out_its_managed_member` | PASS | PASS | PASS |  |
| U5 | FR-11 | `test_u5_the_link_of_a_deleted_invitation_no_longer_works` | PASS | PASS | PASS |  |
| U6 | FR-12 | `test_u6_the_invited_person_must_register_with_the_invited_email` | PASS | PASS | PASS |  |
