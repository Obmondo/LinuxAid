# USB vendor and product ID, as shown by lsusb
type Eit_types::Usb_Id = Pattern[/\A[0-9a-f]{4}:[0-9a-f]{4}\z/]
