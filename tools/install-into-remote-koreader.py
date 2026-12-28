#!/usr/bin/env python3
"""
Installs the plugin into a remote KOReader instance, using SCP to copy the
plugin files.
"""

from argparse import ArgumentParser
from pathlib import Path
import os
import subprocess

def main(host: str, ssh_port: int) -> None:
    DEVICE_TYPE = 'kindle'

    plugin_output_path = Path(subprocess.check_output(
        ['nix', 'build', f'.#rakuyomi.{DEVICE_TYPE}', '--print-out-paths', '--no-link']
    ).decode('utf-8').strip())

    REMOTE_OUTPUT_PATH = '/mnt/us/koreader/plugins/rakuyomi.koplugin'

    # Use sshpass to provide an empty password
    ssh_command = [
        'sshpass', '-p', '', 'ssh', '-p', str(ssh_port),
        '-o', 'StrictHostKeyChecking=accept-new',
        f'root@{host}', f'rm -rf {REMOTE_OUTPUT_PATH}'
    ]
    print('Removing old plugin files from remote device...')
    subprocess.check_call(ssh_command)

    scp_command = [
        'sshpass', '-p', '', 'scp', '-r', '-P', str(ssh_port),
        '-o', 'StrictHostKeyChecking=accept-new',
        str(plugin_output_path), f'root@{host}:{REMOTE_OUTPUT_PATH}',
    ]
    print('Copying new plugin files into remote device...')
    subprocess.check_call(scp_command)

    print('Plugin successfully installed! Please restart KOReader on the target device.')

if __name__ == '__main__':
    parser = ArgumentParser()
    host = os.environ.get('REMOTE_KOREADER_HOST')
    ssh_port = os.environ.get('REMOTE_KOREADER_SSH_PORT')
    parser.add_argument('--host', default=host, required=not host)
    parser.add_argument('--ssh-port', type=int, default=ssh_port, required=not ssh_port)
    args = parser.parse_args()

    main(**vars(args))
