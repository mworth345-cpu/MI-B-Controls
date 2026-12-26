/// toast_startup()

function toasts_startup()
{
	toast_list = ds_list_create()
	toast_amount = 0
	
	toast_script = null
	toast_script_value = null
	toast_mouseon = false
	toast_last = null
	
	http_alert_news = null // v14: no update/news toast on startup (Brooks)
}
