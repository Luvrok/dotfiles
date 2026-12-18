{
  config,
  lib,
  modulesPath,
  ...
}:

{
  imports = [
    (modulesPath + "/installer/scan/not-detected.nix")
  ];

  boot.initrd.availableKernelModules = [
    "nvme"
    "ahci"
    "xhci_pci"
    "usb_storage"
    "usbhid"
    "sd_mod"
  ];
  boot.initrd.kernelModules = [ "amdgpu" ];
  boot.kernelModules = [
    "kvm-amd"
  ];

  boot.kernelParams = [ ];

  boot.extraModulePackages = [ ];

  fileSystems."/" = {
    device = "/dev/disk/by-uuid/ac6ba070-aca5-4c5d-9e74-5d195fa27dd7";
    fsType = "ext4";
  };

  fileSystems."/boot" = {
    device = "/dev/disk/by-uuid/62C4-9268";
    fsType = "vfat";
    options = [
      "fmask=0077"
      "dmask=0077"
    ];
  };

  fileSystems."/media/outer-1" = {
    device = "/dev/disk/by-uuid/1e14c794-e271-4f4f-836c-3fc6636c834a";
    fsType = "ext4";
    options = [
      "noatime"
      "nofail"
      "x-systemd.automount"
      "x-systemd.idle-timeout=600"
      "x-systemd.device-timeout=10s"
    ];
  };

  # sdc1, Apacer 256 GB; format is already on the partition
  fileSystems."/media/outer-2" = {
    device = "/dev/disk/by-uuid/c6ec9a46-246d-4d5f-8156-13080be1c680";
    fsType = "ext4";
    options = [
      "noatime"
      "nofail"
      "x-systemd.automount"
      "x-systemd.idle-timeout=600"
      "x-systemd.device-timeout=10s"
    ];
  };

  # sdb, GIGABYTE 240 GB; empty disk, format as ext4 with label outer-3
  fileSystems."/media/outer-3" = {
    device = "/dev/disk/by-label/outer-3";
    fsType = "ext4";
    options = [
      "noatime"
      "nofail"
      "x-systemd.automount"
      "x-systemd.idle-timeout=600"
      "x-systemd.device-timeout=10s"
    ];
  };

  # zram for compressed swap, plus a disk swapfile for overflow
  zramSwap = {
    enable = true;
    memoryPercent = 25;
    priority = 100;
  };
  swapDevices = [
    {
      device = "/swapfile";
      size = 16384;
    }
  ];

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
  hardware.cpu.amd.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;

  hardware.enableAllFirmware = true;
  hardware.bluetooth.enable = true;
  hardware.bluetooth.powerOnBoot = true;
  hardware.i2c.enable = true;

  time.hardwareClockInLocalTime = false;
}
