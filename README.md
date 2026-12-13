# Pa'l Norte 2027 — Squad Planner

Aplicación web independiente, adaptable a celular, sin dependencias de JavaScript. Incluye 106 apariciones del cartel entregado (36 viernes, 38 sábado, 32 domingo). Los artistas que aparecen varios días se votan por separado. No incluye horarios inventados.

## Probar sin servidor
1. Abre `index.html` en un navegador (mantén `config.js` en la misma carpeta). También puedes servir la carpeta con `python -m http.server 8000` y entrar a `http://localhost:8000`.
2. Escribe tu nombre, crea un grupo en modo local y agrega amigos con **+ Amigo**.
3. Cambia el perfil, vota 0–3 y consulta Ranking. Los datos quedan en el almacenamiento local del navegador; no se sincronizan entre dispositivos.

## Publicar para que cada amigo vote desde su celular
1. Crea un proyecto dedicado en Supabase (https://supabase.com/).
2. Abre SQL Editor, pega `supabase.sql` y ejecuta. No uses un proyecto que ya tenga una función con el mismo nombre.
3. En los ajustes de API copia la Project URL y la clave **publishable** (o la clave anon pública antigua). **Nunca uses service_role ni una clave secreta.**
4. Edita `config.js`, por ejemplo: `window.SQUAD_CONFIG = { url: 'https://TU-PROYECTO.supabase.co', key: 'sb_publishable_TU_CLAVE' };`.
5. Publica la carpeta en un alojamiento web estático (por ejemplo, Vercel mediante un repositorio GitHub o Netlify mediante su mecanismo de despliegue estático). No necesitas compilar. `index.html` debe quedar en la raíz pública. Si usas Vercel selecciona el preset Other/estático, sin comando de build y con la raíz como directorio de salida.
6. Abre la URL publicada, crea sala online, comparte la invitación por WhatsApp y cada amigo elige su propio nombre. Los votos se sincronizan aproximadamente cada 12 segundos y también con el botón Actualizar.

## Reglas de prioridad
- Los artistas con votación completa se agrupan así: consenso (todos votaron 1–3), mayoría (>50%), opiniones divididas (algún interés pero sin mayoría), sin interés. Los pendientes quedan al final y se marcan como tales.
- Dentro de cada categoría: número de interesados, suma, cantidad de 3 y nombre (desempate de visualización). En cruces, el empate real se conserva.
- Cuando estén disponibles los horarios, se pueden agregar inicio, fin y escenario. Se detectan cruces por pares dentro del mismo día y se propone la separación según preferencias individuales. Las horas anteriores a las 06:00 se consideran madrugada del día siguiente. No se consideran trayectos ni se optimiza automáticamente una agenda global.

## Límites y seguridad
Prototipo para un grupo privado de amigos, no servicio público endurecido. Cualquiera con código de sala puede unirse; comparte el código solo con tus amigos. El token de integrante queda en el almacenamiento local y no se expone en la invitación. No hay cuentas, recuperación de perfil ni moderación; al cerrar la sesión online se pierde el acceso al perfil y sus votos quedan en el grupo. No borres el almacenamiento local. Cualquier integrante puede editar horarios. Máximo 30 personas por sala. No hay controles de abuso/rate limiting propios; antes de una publicación abierta, agrega autenticación, controles de acceso y límites de uso. El servidor y el despliegue no han sido configurados ni probados contra un proyecto Supabase real.
