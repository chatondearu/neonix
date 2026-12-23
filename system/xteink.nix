{pkgs, ...}: {
  # Xteink e-reader (ESP32 USB-Serial/JTAG, 303a:1001): access for the local
  # seat user, ignored by ModemManager. Must sort before 73-seat-late.rules for
  # "uaccess" to apply, so this cannot live in services.udev.extraRules.
  services.udev.packages = [
    (pkgs.writeTextFile {
      name = "xteink-udev-rules";
      destination = "/etc/udev/rules.d/70-xteink.rules";
      text = ''
        SUBSYSTEM=="usb", ATTR{idVendor}=="303a", ATTR{idProduct}=="1001", ENV{ID_MM_DEVICE_IGNORE}="1"
        SUBSYSTEM=="tty", ATTRS{idVendor}=="303a", ATTRS{idProduct}=="1001", TAG+="uaccess", ENV{ID_MM_DEVICE_IGNORE}="1"
      '';
    })
  ];
}
