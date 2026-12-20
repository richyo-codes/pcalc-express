import getpass
from pathlib import Path
import sys

from cryptography import x509
from cryptography.hazmat.primitives import hashes
from cryptography.hazmat.primitives.asymmetric import padding
from ykman.device import list_all_devices
from yubikit.core.smartcard import SmartCardConnection
from yubikit.piv import KEY_TYPE, SLOT, PivSession

certificate_path, input_path, output_path = map(Path, sys.argv[1:])
certificate = x509.load_pem_x509_certificate(certificate_path.read_bytes())
devices = list_all_devices([SmartCardConnection])
if len(devices) != 1:
    sys.exit("Connect exactly one PIV-capable YubiKey.")
device, _ = devices[0]
with device.open_connection(SmartCardConnection) as connection:
    piv = PivSession(connection)
    if piv.get_certificate(SLOT.SIGNATURE) != certificate:
        sys.exit("The connected YubiKey's slot 9c certificate does not match the saved certificate.")
    pin = getpass.getpass("YubiKey PIV PIN: ")
    if not 6 <= len(pin.encode()) <= 8:
        sys.exit("The PIV PIN must be 6–8 bytes. No login was attempted.")
    piv.verify_pin(pin)
    del pin
    print("Touch the YubiKey when it flashes.", flush=True)
    data = input_path.read_bytes()
    signature = piv.sign(SLOT.SIGNATURE, KEY_TYPE.RSA2048, data, hashes.SHA256(), padding.PKCS1v15())
    certificate.public_key().verify(signature, data, padding.PKCS1v15(), hashes.SHA256())
    output_path.write_bytes(signature)
