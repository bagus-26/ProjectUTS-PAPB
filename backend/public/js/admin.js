document.addEventListener('DOMContentLoaded', () => {
    document.querySelectorAll('form[data-konfirmasi]').forEach((form) => {
        form.addEventListener('submit', (event) => {
            const pesan = form.dataset.konfirmasi || 'Yakin ingin melanjutkan aksi ini?';

            if (!window.confirm(pesan)) {
                event.preventDefault();
            }
        });
    });
});
