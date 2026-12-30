/* Generado por NOCTRA. Solo toca los diálogos: sobre todo los de abrir y
   guardar archivos de las aplicaciones que dibujan el suyo en vez de pedírselo
   al escritorio. Las ventanas de los programas no cambian. */
/* De aquí toma Telegram, a través de Qt, el color de acento del sistema. Va
   rebajado hacia la base porque encima se escribe en blanco, y el acento, en
   oscuro, es demasiado claro para eso. */
@define-color theme_selected_bg_color {{accent|mix:72}};
window.dialog, dialog.background, window.dialog > headerbar, dialog > headerbar, window.dialog .dialog-action-area, window.dialog > .titlebar { background-color: {{base}}; background-image: none; color: {{ink}}; border-color: transparent; box-shadow: none; }
window.dialog > headerbar button, dialog > headerbar button { background-color: {{surface}}; background-image: none; color: {{ink}}; border: none; border-radius: 11px; box-shadow: none; text-shadow: none; }
window.dialog button.suggested-action, dialog button.suggested-action { background-color: {{ink}}; background-image: none; color: {{void}}; }
window.dialog button.suggested-action:disabled, dialog button.suggested-action:disabled { background-color: {{overlay}}; color: {{inkMute}}; }
filechooser, filechooser box, filechooser stack, filechooser scrolledwindow, filechooser viewport, filechooser treeview.view, filechooser list, filechooser columnview, filechooser listview, filechooser gridview, filechooser placessidebar, filechooser actionbar, filechooser actionbar > revealer > box, filechooser infobar {
  background-color: {{base}}; background-image: none; color: {{ink}}; border-color: transparent; }
filechooser placessidebar row, filechooser .sidebar row { border-radius: 10px; padding: 5px 8px; margin: 1px 6px; color: {{inkSoft}}; }
filechooser placessidebar row:hover, filechooser .sidebar row:hover { background-color: {{surface}}; }
filechooser row:selected, filechooser .view:selected, filechooser treeview.view:selected, filechooser columnview row:selected, filechooser gridview child:selected { background-color: {{accentDeep}}; color: {{ink}}; }
filechooser treeview.view header button, filechooser columnview header button { background: {{base}}; color: {{inkMute}}; border: none; box-shadow: none; }
filechooser entry, filechooser text { caret-color: {{accent}}; }
filechooser entry { background-color: {{surface}}; background-image: none; color: {{ink}}; border: 1px solid transparent; border-radius: 12px; box-shadow: none; padding: 5px 12px; }
filechooser entry:focus, filechooser entry:focus-within { border-color: {{accentDeep}}; box-shadow: none; outline: none; }
filechooser entry selection { background-color: {{accent}}; color: {{accentInk}}; }
filechooser button { background-color: transparent; background-image: none; color: {{ink}}; border: none; border-radius: 11px; box-shadow: none; text-shadow: none; }
filechooser button:hover { background-color: {{raised}}; }
filechooser .path-bar button:checked, filechooser pathbar button:checked, filechooser button:checked { background-color: {{overlay}}; color: {{ink}}; }
filechooser separator, filechooser paned > separator, filechooser paned.horizontal > separator { background-color: {{line}}; background-image: none; border: none; box-shadow: none; min-width: 1px; }
filechooser placessidebar, filechooser .sidebar, filechooser .sidebar-pane { border: none; box-shadow: none; }
filechooser scrollbar { background-color: transparent; border: none; }
filechooser scrollbar slider { background-color: {{lineStrong}}; border-radius: 6px; }
filechooser .dim-label { color: {{inkMute}}; }
